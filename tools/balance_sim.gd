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
#
# Matriz completa automatica (ideia do TOKKEN, aprovada em
# 2026-12-19): descobre o roster em data/characters/*.tres e roda
# todos contra todos dos dois lados, mirrors incluidos, com tabela
# sinalizando confrontos fora da faixa de equilibrio de 45-55%.
#
# Replay deterministico (etapa 0, ideia do DARKLINGS aprovada em
# 2026-12-21): run_match com record=true grava os inputs aplicados
# e o hash de estado (StateHash) de cada frame; run_replay
# re-simula so dos inputs gravados e devolve os hashes pra conferir
# frame a frame. Sem IA no replay: se o hash divergir, vazou
# determinismo em algum lugar.
#
# Relatorio com intervalo de confianca de Wilson 95% e fingerprint
# da medicao (ideia do STICKBLADE ARENA, aprovada em 2026-12-18):
# win rate sem tamanho de amostra engana, e somar medicoes de
# versoes diferentes do balanceamento contamina a decisao.

# Preload explicito: classe nova nao entra no cache global ate reimportar.
const StateHashScript := preload("res://components/game/StateHash.gd")
const FRAME_SEC := 1.0 / 60.0
const BUTTONS := ["punch_light", "punch_heavy", "kick_light", "kick_heavy"]
const DIRECTIONS := [
	Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1),
	Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1),
	Vector2(-1, -1),
]


# --- Estatistica e fingerprint da medicao (STICKBLADE ARENA) ---

# Intervalo de Wilson 95% para wins/n. Retorna Vector2(baixo, alto)
# em fracao 0..1. n=0 devolve o intervalo inteiro, sem quebrar.
static func wilson_interval(wins: int, n: int) -> Vector2:
	if n <= 0:
		return Vector2(0.0, 1.0)
	var z := 1.959964
	var phat := clampf(float(wins) / float(n), 0.0, 1.0)
	var denom := 1.0 + z * z / float(n)
	var centro := (phat + z * z / (2.0 * float(n))) / denom
	var margem := z * sqrt(phat * (1.0 - phat) / float(n)
		+ z * z / (4.0 * float(n * n))) / denom
	return Vector2(clampf(centro - margem, 0.0, 1.0),
		clampf(centro + margem, 0.0, 1.0))

static func _pct(valor: float) -> String:
	return ("%.1f" % (valor * 100.0)).replace(".", ",") + "%"

# Ex.: 55,0% [44,1%-65,4%] (44-36)
static func format_rate(wins: int, losses: int, draws: int = 0) -> String:
	var n := wins + losses + draws
	var intervalo := wilson_interval(wins, n)
	var taxa := float(wins) / float(n) if n > 0 else 0.0
	return "%s [%s-%s] (%d-%d)" % [_pct(taxa), _pct(intervalo.x),
		_pct(intervalo.y), wins, losses]

const BALANCE_BAND_LOW := 0.45
const BALANCE_BAND_HIGH := 0.55
const CHARACTERS_DIR := "res://data/characters"

# Descoberta do roster: todo .tres em data/characters/ e um
# lutador. Adicionar um dos 4 restantes do blueprint e so soltar
# o .tres dele la; a matriz passa a inclui-lo sem mudar codigo.
static func discover_roster_paths(dir_path: String = CHARACTERS_DIR) -> Array:
	return _tres_paths(dir_path)

# Todos os confrontos direcionados de um roster, mirrors incluidos:
# n lutadores geram n*n confrontos (6 lutadores = 36).
static func matrix_matchups(roster_size: int) -> Array:
	var matchups: Array = []
	for i in roster_size:
		for j in roster_size:
			matchups.append([i, j])
	return matchups

# Seed deterministica de cada partida da matriz: mesma seed da
# rodada reproduz a matriz inteira, confronto a confronto.
static func matrix_match_seed(seed_value: int, matchup_index: int,
		match_index: int) -> int:
	return seed_value + matchup_index * 100003 + match_index * 101

# Sinalizacao da faixa de equilibrio combinada (45-55%), pela taxa
# do P1. Mirror nao mede balanceamento entre personagens: mede
# assimetria de lado, entao e sinalizado a parte.
static func balance_flag(p1_wins: int, matches: int, is_mirror: bool) -> String:
	if matches <= 0:
		return "SEM PARTIDAS"
	var taxa := float(p1_wins) / float(matches)
	var dentro := taxa >= BALANCE_BAND_LOW and taxa <= BALANCE_BAND_HIGH
	if is_mirror:
		return "MIRROR ok (lado equilibrado)" if dentro \
			else "MIRROR FORA DA FAIXA (assimetria de lado?)"
	return "OK (45-55%)" if dentro else "FORA DA FAIXA 45-55%"

static func _tres_paths(dir_path: String) -> Array:
	var paths: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return paths
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			paths.append(dir_path + "/" + nome)
	paths.sort()
	return paths

# Manifesto canonico do que define a medicao: parametros da rodada,
# todos os .tres de golpes e personagens (dano, vida, counter,
# personalidade), peso do triangulo, regra de chip lida do codigo
# e parametros do nivel de IA. content_overrides (path -> texto)
# existe pros testes provarem que mudar um valor muda o hash sem
# tocar nos arquivos de verdade.
static func measurement_manifest(seed_value: int, level: int,
		matches: int, rounds_to_win: int,
		content_overrides: Dictionary = {}) -> String:
	var partes: Array[String] = []
	partes.append("seed=%d level=%d matches=%d rounds_to_win=%d" % [
		seed_value, level, matches, rounds_to_win])
	partes.append("triangle_weight=%s" % str(CharacterData.TRIANGLE_WEIGHT))
	if level >= 0 and level < AIInputComponent.LEVELS.size():
		partes.append("ai_level=%s" % str(AIInputComponent.LEVELS[level]))
	var hurt := FileAccess.get_file_as_string(
		"res://components/box/HurtBoxComponent.gd")
	for linha in hurt.split("\n"):
		if "base_damage >=" in linha and "final_damage" in linha:
			partes.append("chip_rule=" + linha.strip_edges())
	for dir_path in ["res://data/characters", "res://data/moves"]:
		for path in _tres_paths(dir_path):
			var conteudo := String(content_overrides.get(path,
				FileAccess.get_file_as_string(path)))
			partes.append(path + "\n" + conteudo)
	return "\n---\n".join(partes)

static func fingerprint_for_manifest(manifest: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(manifest.to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)

static func measurement_fingerprint(seed_value: int, level: int,
		matches: int, rounds_to_win: int,
		content_overrides: Dictionary = {}) -> String:
	return fingerprint_for_manifest(measurement_manifest(
		seed_value, level, matches, rounds_to_win, content_overrides))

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
	for path in discover_roster_paths():
		var data = load(path)
		if data != null and String(data.get("character_id")) != "":
			_characters.append(data)

func character_name(index: int) -> String:
	return String(_characters[index].character_id)

func roster_names() -> Array:
	var nomes: Array = []
	for i in _characters.size():
		nomes.append(character_name(i))
	return nomes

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

func _tick_ai_for(ai: AIInputComponent, fighter: Fighter, target: Fighter) -> Dictionary:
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
	return {"dir": d["direction"], "action": String(d["action"]),
		"actions": (d.get("actions", []) as Array).duplicate()}

# Uma partida CPU x CPU. Retorna vencedor (0 empate, 1 P1, 2 P2),
# rounds jogados, frames de luta e HP final dos dois.
func run_match(p1_index: int, p2_index: int, seed_value: int,
		level: int = 2, rounds_to_win: int = 2,
		record: bool = false) -> Dictionary:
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
	var recorded_inputs: Array = []
	var recorded_hashes: Array = []
	var recorded_snapshots: Array = []
	while mm.phase != mm.Phase.MATCH_OVER and total_frames < max_total:
		var frame_inputs := {"p1": _zero_input(), "p2": _zero_input()}
		if mm.phase == mm.Phase.FIGHTING:
			frame_inputs["p1"] = _tick_ai_for(ai1, p1, p2)
			frame_inputs["p2"] = _tick_ai_for(ai2, p2, p1)
			fight_frames += 1
		else:
			_set_override(p1, Vector2.ZERO, "")
			_set_override(p2, Vector2.ZERO, "")
		if record:
			recorded_inputs.append(frame_inputs)
		await get_tree().physics_frame
		SimClock.advance(FRAME_SEC)
		total_frames += 1
		if record:
			recorded_snapshots.append(StateHashScript.snapshot_string(mm))
			recorded_hashes.append(StateHashScript.snapshot_hash(mm))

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
	var resultado := {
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
	if record:
		resultado["inputs"] = recorded_inputs
		resultado["hashes"] = recorded_hashes
		resultado["snapshots"] = recorded_snapshots
	return resultado

static func _zero_input() -> Dictionary:
	return {"dir": Vector2.ZERO, "action": "", "actions": []}

# Re-simula uma partida gravada aplicando so os inputs, frame a
# frame, do mesmo estado inicial de run_match. mirror_hash=true
# devolve o hash espelhado (pra comparar lados trocados).
func run_replay(p1_index: int, p2_index: int, inputs: Array,
		rounds_to_win: int = 2, mirror_hash: bool = false) -> Dictionary:
	if mm.training_mode:
		mm.set_training_mode(false)
		await wait_frames(2)
	_apply_characters(p1_index, p2_index)
	mm.rounds_to_win = rounds_to_win
	if mm.phase == mm.Phase.SELECT:
		mm.confirm_selection()
	else:
		mm.start_new_match()
	_apply_characters(p1_index, p2_index)
	_reset_input_state(p1)
	_reset_input_state(p2)
	SimClock.enable_virtual(0)
	var hashes: Array = []
	var snapshots: Array = []
	for frame in inputs:
		for lado in ["p1", "p2"]:
			var fighter: Fighter = p1 if lado == "p1" else p2
			var inp: Dictionary = frame[lado]
			_set_override(fighter, inp["dir"], String(inp["action"]),
				inp["actions"])
		await get_tree().physics_frame
		SimClock.advance(FRAME_SEC)
		snapshots.append(StateHashScript.snapshot_string(mm, mirror_hash))
		hashes.append(StateHashScript.snapshot_hash(mm, mirror_hash))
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
	return {"winner": winner, "hashes": hashes, "snapshots": snapshots,
		"p1_wins": mm.p1_wins, "p2_wins": mm.p2_wins,
		"hp1": hp1, "hp2": hp2}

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
		# Inclui resultado de contato e golpes usados da sequencia.
		cancel.reset_combo_state()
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
	var matchups := matrix_matchups(_characters.size())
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
			var match_seed := matrix_match_seed(seed_value, m, k)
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
		"roster": roster_names(),
		"fingerprint": measurement_fingerprint(seed_value, level,
			matches_per_matchup, rounds_to_win),
		"seed": seed_value, "level": level,
		"rounds_to_win": rounds_to_win,
		"matches_per_matchup": matches_per_matchup,
		"matchups": results,
	}

# Modo matriz (TOKKEN): mesmo motor do round-robin, com o roster
# descoberto dos .tres e tabela-resumo sinalizada ao final.
func run_matrix(matches_per_matchup: int, seed_value: int,
		level: int = 2, rounds_to_win: int = 2) -> Dictionary:
	var result := await run_round_robin(matches_per_matchup, seed_value,
		level, rounds_to_win)
	result["mode"] = "matrix"
	return result

func format_matrix_report(result: Dictionary) -> String:
	var roster: Array = result.get("roster", [])
	var lines: Array[String] = []
	lines.append("=== MATRIZ COMPLETA IA x IA (seed %d, IA nivel %d, melhor de %d rounds) ===" % [
		int(result["seed"]), int(result["level"]),
		int(result["rounds_to_win"]) * 2 - 1])
	lines.append("roster descoberto em data/characters/*.tres: %s (%d lutadores, %d confrontos direcionados incl. mirrors, %d partidas por confronto)" % [
		", ".join(roster), roster.size(),
		(result["matchups"] as Array).size(),
		int(result["matches_per_matchup"])])
	lines.append("fingerprint da medicao: %s (nao some medicoes com fingerprint diferente)" % String(result.get("fingerprint", "?")))
	lines.append("faixa de equilibrio combinada: 45-55% (win rate do P1, intervalo de Wilson 95%)")
	lines.append("confronto | placar P1-P2-E | win rate P1 [Wilson 95%] | duracao media do round | sinalizacao")
	var totals: Dictionary = {}
	var fora := 0
	for agg in result["matchups"]:
		var matches := int(agg["matches"])
		var p1w := int(agg["p1_match_wins"])
		var p2w := int(agg["p2_match_wins"])
		var draws := int(agg["draws"])
		var avg_sec := 0.0
		if int(agg["rounds"]) > 0:
			avg_sec = float(agg["fight_frames"]) / 60.0 / float(agg["rounds"])
		var is_mirror := String(agg["p1_name"]) == String(agg["p2_name"])
		var flag := balance_flag(p1w, matches, is_mirror)
		if flag.begins_with("FORA") or flag.begins_with("MIRROR FORA"):
			fora += 1
		lines.append("%s (P1) x %s (P2) | %d-%d-%d | %s | %.1fs | %s" % [
			agg["p1_name"], agg["p2_name"], p1w, p2w, draws,
			format_rate(p1w, p2w, draws), avg_sec, flag])
		if not is_mirror:
			for entry in [[agg["p1_name"], p1w, p2w], [agg["p2_name"], p2w, p1w]]:
				var t: Dictionary = totals.get(entry[0],
					{"wins": 0, "losses": 0, "draws": 0})
				t["wins"] += int(entry[1])
				t["losses"] += int(entry[2])
				t["draws"] += draws
				totals[entry[0]] = t
	lines.append("--- win rate por personagem (sem mirrors) ---")
	for nome in totals:
		var t: Dictionary = totals[nome]
		var jogos := int(t["wins"]) + int(t["losses"]) + int(t["draws"])
		lines.append("%s: %s (%dV %dD %dE em %d partidas)" % [
			nome, format_rate(int(t["wins"]), int(t["losses"]),
				int(t["draws"])),
			int(t["wins"]), int(t["losses"]), int(t["draws"]), jogos])
	lines.append("confrontos sinalizados fora da faixa: %d de %d" % [
		fora, (result["matchups"] as Array).size()])
	return "\n".join(lines)

func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("=== HARNESS IA x IA (seed %d, IA nivel %d, melhor de %d rounds) ===" % [
		int(result["seed"]), int(result["level"]),
		int(result["rounds_to_win"]) * 2 - 1])
	lines.append("fingerprint da medicao: %s (hash de: parametros da rodada, .tres de golpes/personagens incl. vida/counter/personalidade, peso do triangulo, regra de chip e nivel de IA; nao some medicoes com fingerprint diferente)" % String(result.get("fingerprint", "?")))
	lines.append("win rates com intervalo de confianca de Wilson 95%")
	var totals: Dictionary = {}
	for agg in result["matchups"]:
		var matches := int(agg["matches"])
		var p1w := int(agg["p1_match_wins"])
		var p2w := int(agg["p2_match_wins"])
		var avg_sec := 0.0
		if int(agg["rounds"]) > 0:
			avg_sec = float(agg["fight_frames"]) / 60.0 / float(agg["rounds"])
		lines.append("%s (P1) x %s (P2): %d partidas | P1 %s | P2 %s | empates %d | rounds %d | duracao media do round %.1fs" % [
			agg["p1_name"], agg["p2_name"], matches,
			format_rate(p1w, p2w, int(agg["draws"])),
			format_rate(p2w, p1w, int(agg["draws"])),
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
		lines.append("%s: %s (%dV %dD %dE em %d partidas)" % [
			nome, format_rate(int(t["wins"]), int(t["losses"]),
				int(t["draws"])),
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
