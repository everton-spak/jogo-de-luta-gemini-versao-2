extends Node

# Harness de balanceamento por simulacao IA x IA + fuzz de inputs
# (ideia do Iron Verdict, aprovada pelo Everton em 2026-12-16).
#
# Ferramenta de desenvolvimento: nao muda gameplay, numeros nem
# comandos. Dirige os dois lutadores pela IA existente (AiInput.gd)
# via override do InputComponent, com seed fixa e relogio virtual
# (SimClock), entao a mesma seed reproduz a mesma partida mesmo
# rodando headless com --fixed-fps. Serve pra medir win rate por
# matchup quando os outros lutadores do blueprint entrarem e pra
# cacar estado travado/valor invalido com inputs aleatorios.
#
# Uso pela linha de comando: tools/run_balance.gd. Testes:
# tests/test_balance_harness.gd.

const FRAME_SEC := 1.0 / 60.0
const BUTTONS := ["punch_light", "punch_heavy", "kick_light", "kick_heavy"]
const DIRECTIONS := [
	Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1),
	Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1),
	Vector2(-1, -1),
]

var cena: Node = null
var p1: Fighter = null
var p2: Fighter = null
var mm: MatchManager = null
var _characters: Array = []

func setup(cena_node: Node) -> void:
	cena = cena_node
	p1 = cena.get_node("Player1") as Fighter
	p2 = cena.get_node("Opponent") as Fighter
	mm = cena.get_node("MatchManager") as MatchManager
	_characters.clear()
	for path in mm.CHARACTER_PATHS:
		_characters.append(load(path))

func character_name(index: int) -> String:
	return String(_characters[index].character_id)

# Espera n frames de fisica avancando o relogio virtual junto.
func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		SimClock.advance(FRAME_SEC)

func _apply_characters(p1_index: int, p2_index: int) -> void:
	mm.p1_character_index = p1_index
	p1.apply_character(_characters[p1_index])
	p2.apply_character(_characters[p2_index])

func _set_override(fighter: Fighter, direction: Vector2, action: String,
		actions: Array = []) -> void:
	var inp = fighter.get_component("InputComponent")
	if not inp:
		return
	inp.override_active = true
	inp.override_direction = direction
	inp.override_held = ""
	# Dois botões no mesmo frame (dash LP+LK da IA).
	inp.override_just_pressed_list = actions.duplicate()
	inp.override_held_list.clear()
	inp.override_just_released_list.clear()
	if action != "":
		inp.override_just_pressed = action

func _tick_ai_for(ai: AIInputComponent, fighter: Fighter, target: Fighter) -> void:
	var dist := absf(fighter.global_position.x - target.global_position.x)
	var facing := signf(target.global_position.x - fighter.global_position.x)
	if facing == 0.0:
		facing = 1.0 if fighter == p1 else -1.0
	var attacking := false
	var fsm = fighter.target_fighter.get("root_fsm") if fighter.target_fighter else null
	if fsm:
		attacking = "Attacking" in fsm.get_tags()
	var proj_dist := AIInputComponent.incoming_projectile_distance(fighter)
	var d := ai.tick(dist, facing, attacking, proj_dist,
		AIInputComponent.is_neutral_ground(fighter),
		AIInputComponent.context_for(fighter, target))
	_set_override(fighter, d["direction"], String(d["action"]),
		d.get("actions", []))

# Uma partida CPU x CPU. Retorna vencedor (0 empate, 1 P1, 2 P2),
# rounds jogados, frames de luta e HP final dos dois.
func run_match(p1_index: int, p2_index: int, seed_value: int,
		level: int = 2, rounds_to_win: int = 2) -> Dictionary:
	if mm.training_mode:
		mm.set_training_mode(false)
		await wait_frames(2)
	_apply_characters(p1_index, p2_index)
	mm.rounds_to_win = rounds_to_win
	var ai1 := AIInputComponent.new()
	ai1.apply_level(level)
	ai1.set_seed(seed_value)
	ai1.apply_personality(p1.character_data)
	var ai2 := AIInputComponent.new()
	ai2.apply_level(level)
	ai2.set_seed(seed_value + 7919)
	ai2.apply_personality(p2.character_data)
	if mm.phase == mm.Phase.SELECT:
		mm.confirm_selection()
	else:
		mm.start_new_match()
	# confirm/start limpam overrides; reaplica os personagens por
	# garantia (start_new_match nao reaplica, mas mirror precisa).
	_apply_characters(p1_index, p2_index)
	# Buffer/carga de input nao resetam entre partidas no jogo;
	# sem limpar, a partida seguinte herda carga do fim da anterior
	# e a mesma seed nao reproduz.
	_reset_input_state(p1)
	_reset_input_state(p2)
	# Zera o relogio virtual: a fase fracionaria do msec muda o
	# debounce direcional de 20ms entre partidas.
	SimClock.enable_virtual(0)

	var fight_frames := 0
	var total_frames := 0
	var max_total := rounds_to_win * 60 * 140
	while mm.phase != mm.Phase.MATCH_OVER and total_frames < max_total:
		if mm.phase == mm.Phase.FIGHTING:
			_tick_ai_for(ai1, p1, p2)
			_tick_ai_for(ai2, p2, p1)
			fight_frames += 1
		else:
			_set_override(p1, Vector2.ZERO, "")
			_set_override(p2, Vector2.ZERO, "")
		await get_tree().physics_frame
		SimClock.advance(FRAME_SEC)
		total_frames += 1

	var hp1 := _health(p1)
	var hp2 := _health(p2)
	var winner := 0
	if mm.p1_wins > mm.p2_wins:
		winner = 1
	elif mm.p2_wins > mm.p1_wins:
		winner = 2
	elif hp1 > hp2:
		winner = 1
	elif hp2 > hp1:
		winner = 2
	return {
		"winner": winner,
		"p1_wins": mm.p1_wins,
		"p2_wins": mm.p2_wins,
		"rounds": mm.p1_wins + mm.p2_wins,
		"fight_frames": fight_frames,
		"total_frames": total_frames,
		"hp1": hp1,
		"hp2": hp2,
		"timed_out": mm.phase != mm.Phase.MATCH_OVER,
	}

func _reset_input_state(fighter: Fighter) -> void:
	# Estado que vaza entre partidas e quebra a reprodutibilidade
	# da mesma seed (charge grace, buffer de super jump, overrides).
	fighter.air_dash_used = false
	fighter.wall_cling_used = false
	var inp = fighter.get_component("InputComponent")
	if inp:
		inp.override_direction = Vector2.ZERO
		inp.override_just_pressed = ""
		inp.override_held = ""
		inp.override_just_pressed_list.clear()
		inp.override_held_list.clear()
		inp.override_just_released_list.clear()
	var dodge_move = fighter.find_child("DodgeMove", true, false)
	if dodge_move:
		# Timestamp do cooldown do dodge: com o relogio virtual zerado,
		# a partida seguinte herdaria o lockout da anterior.
		dodge_move._last_dodge_start_ms = 0
		dodge_move._last_lr_tap_ms = 0
		dodge_move._last_lr_tap_x = 0.0
	var wall_splat = fighter.get_component("WallSplatComponent")
	if wall_splat:
		wall_splat._last_splat_ms = 0
	var jump_move = fighter.find_child("JumpMove", true, false)
	if jump_move:
		jump_move._down_buffer_frames = 0
	# Contadores de combo com timestamp da partida anterior: com o
	# relogio virtual zerado, o timeout nunca vence e o guard/stun
	# da partida nova herda o combo velho.
	var guard_meter = fighter.get_component("GuardMeterComponent")
	if guard_meter:
		guard_meter._blocks_in_combo = 0
		guard_meter._last_block_ms = 0
		guard_meter._was_critical = false
	var stun_system = fighter.get_component("StunSystemComponent")
	if stun_system:
		stun_system._hits_in_combo = 0
		stun_system._last_hit_ms = 0
		stun_system._was_critical = false
	var cancel = fighter.get_component("CancelComponent")
	if cancel:
		cancel._special_cancels_used = 0
		cancel._hit_confirmed = false
		cancel._current_attack_name = ""
	var attack = fighter.get_component("AttackComponent")
	if attack:
		attack._frames = 0
		attack._launched = false
		attack._active_ended = false
		attack._recovered = false
	var buf = fighter.get_component("InputBufferComponent")
	if not buf:
		return
	if buf.history:
		buf.history._buffer.clear()
		buf.history.last_consumed_action = ""
		buf.history.last_consumed_time = 0
	if buf.charge:
		buf.charge._dir_charge_time = {"B": 0.0, "D": 0.0}
		buf.charge._dir_drop_time = {"B": 0, "D": 0}
		buf.charge._btn_charge_time.clear()
	buf._pending_dir = ""
	buf._pending_dir_start_ms = 0
	buf._last_added_dir = ""
	buf.last_query = {}

func _health(fighter: Fighter) -> int:
	var hp = fighter.get_component("HealthComponent")
	return int(hp.current_health) if hp else 0

# Round-robin: cada personagem contra cada outro dos dois lados,
# incluindo mirrors. matches_per_matchup partidas por confronto.
func run_round_robin(matches_per_matchup: int, seed_value: int,
		level: int = 2, rounds_to_win: int = 2) -> Dictionary:
	var matchups: Array = []
	var n := _characters.size()
	for i in n:
		for j in n:
			matchups.append([i, j])
	var results: Array = []
	for m in matchups.size():
		var pair: Array = matchups[m]
		var agg := {
			"p1_index": pair[0], "p2_index": pair[1],
			"p1_name": character_name(pair[0]),
			"p2_name": character_name(pair[1]),
			"matches": 0, "p1_match_wins": 0, "p2_match_wins": 0,
			"draws": 0, "rounds": 0, "fight_frames": 0,
		}
		for k in matches_per_matchup:
			var match_seed := seed_value + m * 100003 + k * 101
			var r := await run_match(pair[0], pair[1], match_seed,
				level, rounds_to_win)
			agg["matches"] += 1
			agg["rounds"] += int(r["rounds"])
			agg["fight_frames"] += int(r["fight_frames"])
			match int(r["winner"]):
				1: agg["p1_match_wins"] += 1
				2: agg["p2_match_wins"] += 1
				_: agg["draws"] += 1
		results.append(agg)
	return {
		"seed": seed_value, "level": level,
		"rounds_to_win": rounds_to_win,
		"matches_per_matchup": matches_per_matchup,
		"matchups": results,
	}

func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("=== HARNESS IA x IA (seed %d, IA nivel %d, melhor de %d rounds) ===" % [
		int(result["seed"]), int(result["level"]),
		int(result["rounds_to_win"]) * 2 - 1])
	var totals: Dictionary = {}
	for agg in result["matchups"]:
		var matches := int(agg["matches"])
		var p1w := int(agg["p1_match_wins"])
		var p2w := int(agg["p2_match_wins"])
		var avg_sec := 0.0
		if int(agg["rounds"]) > 0:
			avg_sec = float(agg["fight_frames"]) / 60.0 / float(agg["rounds"])
		lines.append("%s (P1) x %s (P2): %d partidas | P1 %.1f%% (%d) | P2 %.1f%% (%d) | empates %d | rounds %d | duracao media do round %.1fs" % [
			agg["p1_name"], agg["p2_name"], matches,
			100.0 * p1w / maxi(matches, 1), p1w,
			100.0 * p2w / maxi(matches, 1), p2w,
			int(agg["draws"]), int(agg["rounds"]), avg_sec])
		# Agregado por personagem, mirrors fora (senao vitoria e
		# derrota do mesmo personagem inflam os dois lados).
		if agg["p1_name"] != agg["p2_name"]:
			for entry in [[agg["p1_name"], p1w, p2w], [agg["p2_name"], p2w, p1w]]:
				var t: Dictionary = totals.get(entry[0],
					{"wins": 0, "losses": 0, "draws": 0})
				t["wins"] += int(entry[1])
				t["losses"] += int(entry[2])
				t["draws"] += int(agg["draws"])
				totals[entry[0]] = t
	lines.append("--- win rate por personagem (sem mirrors) ---")
	for nome in totals:
		var t: Dictionary = totals[nome]
		var jogos := int(t["wins"]) + int(t["losses"]) + int(t["draws"])
		lines.append("%s: %.1f%% (%dV %dD %dE em %d partidas)" % [
			nome, 100.0 * int(t["wins"]) / maxi(jogos, 1),
			int(t["wins"]), int(t["losses"]), int(t["draws"]), jogos])
	return "\n".join(lines)

# Fuzz de inputs aleatorios nos dois lutadores (modo treino, pra
# luta nao acabar no KO), checando invariantes a cada frame.
func run_fuzz(frames: int, seed_value: int,
		p1_index: int = 0, p2_index: int = 1) -> Dictionary:
	_apply_characters(p1_index, p2_index)
	if not mm.training_mode:
		mm.set_training_mode(true)
	_apply_characters(p1_index, p2_index)
	_reset_input_state(p1)
	_reset_input_state(p2)
	await wait_frames(5)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var plans := [_new_fuzz_plan(rng), _new_fuzz_plan(rng)]
	var fighters := [p1, p2]
	var violations: Array = []
	var stuck := [{"sig": "", "count": 0}, {"sig": "", "count": 0}]
	for frame in frames:
		for side in 2:
			_apply_fuzz_plan(fighters[side], plans[side], rng)
		await get_tree().physics_frame
		SimClock.advance(FRAME_SEC)
		for side in 2:
			_check_fighter(fighters[side], side, frame, seed_value, violations)
			_check_stuck(fighters[side], side, frame, seed_value,
				violations, stuck[side])
	return {
		"frames": frames, "seed": seed_value,
		"violations": violations,
	}

func _new_fuzz_plan(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"dir": Vector2.ZERO, "held": [], "just_pressed": [],
		"just_released": [], "frames_left": 0,
	}

# A cada 1-20 frames sorteia direcao nova e botoes (inclui compostos:
# dois botoes no mesmo frame, ex. LP+LK dash, HK+HP charge).
func _apply_fuzz_plan(fighter: Fighter, plan: Dictionary,
		rng: RandomNumberGenerator) -> void:
	plan["just_pressed"] = []
	plan["just_released"] = []
	plan["frames_left"] = int(plan["frames_left"]) - 1
	if int(plan["frames_left"]) <= 0:
		plan["frames_left"] = rng.randi_range(1, 20)
		plan["dir"] = DIRECTIONS[rng.randi_range(0, DIRECTIONS.size() - 1)]
		var novos_held: Array = []
		var qtd := rng.randi_range(0, 2)
		for i in qtd:
			var btn: String = BUTTONS[rng.randi_range(0, BUTTONS.size() - 1)]
			if btn not in novos_held:
				novos_held.append(btn)
		for btn in plan["held"]:
			if btn not in novos_held:
				plan["just_released"].append(btn)
		for btn in novos_held:
			if btn not in plan["held"]:
				plan["just_pressed"].append(btn)
		plan["held"] = novos_held
	var inp = fighter.get_component("InputComponent")
	if not inp:
		return
	inp.override_active = true
	inp.override_direction = plan["dir"]
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = (plan["just_pressed"] as Array).duplicate()
	inp.override_held_list = (plan["held"] as Array).duplicate()
	inp.override_just_released_list = (plan["just_released"] as Array).duplicate()

func _add_violation(violations: Array, frame: int, seed_value: int,
		side: int, what: String) -> void:
	if violations.size() < 20:
		violations.append("seed %d frame %d P%d: %s" % [
			seed_value, frame, side + 1, what])

func _check_fighter(fighter: Fighter, side: int, frame: int,
		seed_value: int, violations: Array) -> void:
	var pos := fighter.global_position
	if not (is_finite(pos.x) and is_finite(pos.y)):
		_add_violation(violations, frame, seed_value, side,
			"posicao nao finita %s" % str(pos))
	elif pos.x < -150.0 or pos.x > 2070.0 or pos.y < -800.0 or pos.y > 1300.0:
		_add_violation(violations, frame, seed_value, side,
			"posicao fora da arena %s" % str(pos))
	var vel := fighter.velocity
	if not (is_finite(vel.x) and is_finite(vel.y)) or vel.length() > 5000.0:
		_add_violation(violations, frame, seed_value, side,
			"velocidade invalida %s" % str(vel))
	var hp = fighter.get_component("HealthComponent")
	if hp and (hp.current_health < 0 or hp.current_health > hp.max_health):
		_add_violation(violations, frame, seed_value, side,
			"HP fora de [0, %d]: %d" % [hp.max_health, hp.current_health])
	var fsm = fighter.get("root_fsm")
	if fsm == null or fsm.get_active_leaf() == null:
		_add_violation(violations, frame, seed_value, side,
			"FSM sem estado ativo")

# Estado + posicao + HP identicos por muito tempo com input mudando
# = travado. 900 frames (15s) e bem acima de qualquer animacao.
func _check_stuck(fighter: Fighter, side: int, frame: int,
		seed_value: int, violations: Array, track: Dictionary) -> void:
	var fsm = fighter.get("root_fsm")
	var leaf = fsm.get_active_leaf() if fsm else null
	var sig := "%s|%d,%d|%d" % [
		String(leaf.name) if leaf else "?",
		roundi(fighter.global_position.x),
		roundi(fighter.global_position.y),
		_health(fighter)]
	if sig == String(track["sig"]):
		track["count"] = int(track["count"]) + 1
		if int(track["count"]) == 900:
			_add_violation(violations, frame, seed_value, side,
				"estado travado ha 900 frames: " + sig)
	else:
		track["sig"] = sig
		track["count"] = 0
