extends Node

# Testador de combos existentes sobre o grafo de cancels (ideia do
# Framesmith adaptada, aprovada pelo Everton em 2026-12-31):
# executa as rotas que o grafo (tools/combo_graph.gd) ja permite
# na simulacao real e diagnostica elo a elo quais pegam e quais
# nao pegam, e por que: personagem muito separado, perto demais
# (passou do defensor), passou por baixo em combo aereo, defensor
# ja livre quando o golpe chegou (conectou mas nao e combo),
# cancel recusado, etc. NAO cria combo novo nem excecao de cancel:
# so mede o que ja existe, pra servir de testador hoje e de mapa
# pra criar combos no futuro.
#
# Como executa: entra direto nos estados folha (sem motion/charge
# de input) respeitando a politica do CancelComponent
# (can_cancel + register_cancel) e os gates de stance/cooldown do
# change_state. Ou seja, mede geometria, timing e hitstun reais
# das caixas/fisica; nao mede dificuldade de execucao do comando.
# Cancel no frame mais cedo possivel apos o contato. Defensor
# parado (ou bloqueando em pe na amostra de block). Amostragem
# declarada no relatorio: todas as rotas de hit de profundidade 2
# dos dois personagens contra o outro, varredura de distancia do
# golpe de abertura, varredura de altura dos aereos e as rotas dos
# Combo Trials (profundidade 3) em duas distancias.
#
# Rode headless:
#   godot --headless --fixed-fps 600 --path . \
#       --script res://tools/run_combo_tester.gd -- \
#       --out=docs/testador-de-combos.md
# Sem --out imprime o relatorio. --quick reduz a amostragem
# (so trials + varreduras), pro teste de regressao.

const Graph := preload("res://tools/combo_graph.gd")
const BalanceSim := preload("res://tools/balance_sim.gd")

const GROUND_Y := 920.0
const ATTACKER_X := 700.0
const ROUTE_DISTANCE := 150.0
const AIR_HEIGHT := 220.0
const SWEEP_DISTANCES := [110.0, 180.0, 260.0, 340.0]
const AIR_HEIGHTS := [140.0, 240.0, 340.0]
const TRIAL_DISTANCES := [130.0, 190.0]

var cena: Node
var sim: Node
var mm: Node
var p1: Node
var p2: Node
var _frame := 0
var _tree: SceneTree

# ---------- infraestrutura de simulacao ----------

func setup_scene(tree: SceneTree = null) -> void:
	_tree = tree if tree != null else get_tree()
	cena = load("res://scenes/cenario.tscn").instantiate()
	_tree.root.add_child(cena)
	for i in 3:
		await _tree.physics_frame
	sim = BalanceSim.new()
	_tree.root.add_child(sim)
	sim.setup(cena)
	await sim.wait_frames(3)
	mm = sim.mm
	p1 = sim.p1
	p2 = sim.p2
	if not mm.training_mode:
		mm.set_training_mode(true)
	mm.dummy_mode = 0
	mm.ai_enabled = false
	SimClock.enable_virtual(0)
	for i in 3:
		await _step(false)

func teardown() -> void:
	SimClock.disable_virtual()

func _override(fighter: Node, direction: Vector2) -> void:
	var inp = fighter.get_component("InputComponent")
	inp.override_active = true
	inp.override_direction = direction
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list = []
	inp.override_just_released_list = []

func _step(defender_block: bool) -> void:
	_override(p1, Vector2.ZERO)
	# Defensor a direita do atacante: bloquear em pe = segurar pra
	# tras (direita).
	_override(p2, Vector2(1, 0) if defender_block else Vector2.ZERO)
	await _tree.physics_frame
	SimClock.advance(1.0 / 60.0)
	_frame += 1

func _leaf(fighter: Node) -> Node:
	return fighter.root_fsm.get_active_leaf()

func _leaf_name(fighter: Node) -> String:
	var leaf := _leaf(fighter)
	return String(leaf.name) if leaf else "?"

func _tags(fighter: Node) -> Array:
	return fighter.root_fsm.get_tags()

func _state(fighter: Node, state_name: String) -> Node:
	return fighter.root_fsm.find_state_recursive(state_name)

func _hp(fighter: Node) -> int:
	return int(fighter.get_component("HealthComponent").current_health)

func _spacing() -> Vector2:
	return Vector2(p2.global_position.x - p1.global_position.x,
		p2.global_position.y - p1.global_position.y)

func _cleanup_projectiles() -> void:
	var stack: Array = [cena]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is HadoukenProjectile:
			node.queue_free()
		for child in node.get_children():
			stack.append(child)

func reset_trial(distance: float, height: float = 0.0) -> void:
	_cleanup_projectiles()
	# Reset completo do MatchManager (stance, orcamento, cooldown,
	# condicional, status, armadura, hitstop, caixas, vida, guard,
	# stun, postura, Idle, facing): sem ele, estado da tentativa
	# anterior vaza e o diagnostico depende da ordem.
	mm._reset_single_fighter(p1,
		Vector2(ATTACKER_X, GROUND_Y - height), 1.0)
	mm._reset_single_fighter(p2,
		Vector2(ATTACKER_X + distance, GROUND_Y), -1.0)
	for fighter in [p1, p2]:
		fighter.get_component("CancelComponent").reset_combo_state()
		var meter = fighter.get_component("MeterBar")
		if meter:
			meter.current_value = meter.max_value

# Amostras de geometria do elo: hitboxes ligadas do atacante
# (corpo-a-corpo e projeteis dele) contra a hurtbox do defensor.
func _sample_boxes(samples: Array) -> void:
	var hurt = p2.get_component("HurtboxComponent")
	if hurt == null or not hurt.is_active():
		return
	var hurt_rect: Rect2 = hurt.world_rect()
	var hitbox = p1.get_component("HitboxComponent")
	if hitbox != null and hitbox.is_active():
		# Throw mira a ThrowHurtbox, nao a hurtbox comum.
		var target_rect := hurt_rect
		if hitbox.is_throw:
			var throw_hurt = p2.get_component("ThrowHurtboxComponent")
			if throw_hurt != null and throw_hurt.is_active():
				target_rect = throw_hurt.world_rect()
		samples.append({"hit": hitbox.world_rect(),
			"hurt": target_rect})
	var stack: Array = [cena]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is HadoukenProjectile:
			var proj_hit = node.hitbox_component()
			if proj_hit != null and proj_hit.fighter == p1 \
					and proj_hit.is_active():
				samples.append({"hit": proj_hit.world_rect(),
					"hurt": hurt_rect})
		for child in node.get_children():
			stack.append(child)

func _enter_move(move_name: String) -> bool:
	var target := _state(p1, move_name)
	if target == null:
		return false
	var cancel = p1.get_component("CancelComponent")
	cancel.register_cancel(_leaf(p1), target)
	p1.root_fsm.change_state(move_name, {})
	return _leaf_name(p1) == move_name

# Espera o contato do golpe atual (hit/block) ou o fim dele.
# Retorna o diagnostico do elo.
func _wait_contact(move_name: String, defender_block: bool,
		max_frames: int = 420) -> Dictionary:
	var cancel = p1.get_component("CancelComponent")
	var hp_before := _hp(p2)
	var samples: Array = []
	var start_frame := _frame
	var min_spacing_x := INF
	var defender_was_hurt := "Hurt" in _tags(p2) \
		or "Thrown" in _tags(p2)
	for i in max_frames:
		# Amostra antes e depois do passo: janela ativa curta
		# (3f) pode ligar e desligar entre dois pos-passo.
		_sample_boxes(samples)
		await _step(defender_block)
		_sample_boxes(samples)
		var spacing := _spacing()
		min_spacing_x = minf(min_spacing_x, spacing.x)
		var result := String(cancel.contact_result())
		if result in ["hit", "block"] or _hp(p2) < hp_before:
			var tags := _tags(p2)
			return {
				"move": move_name,
				"result": "block" if result == "block" else "hit",
				"frame": _frame - start_frame,
				"spacing_x": spacing.x,
				"spacing_y": spacing.y,
				"defender_state": _leaf_name(p2),
				"defender_hurt": "Hurt" in tags or "Thrown" in tags,
				"defender_was_hurt": defender_was_hurt,
				"damage": hp_before - _hp(p2),
				"samples": samples.size(),
			}
		var leaf := _leaf(p1)
		if leaf == null or int(leaf.cancel_tier_dim) == 0:
			# Golpe acabou (ou foi interrompido) sem contato.
			# Projetil ainda voando pode conectar depois: espera
			# enquanto houver projetil vivo do atacante.
			if not _has_live_projectile():
				break
		if "Hurt" in _tags(p1):
			break
	var classified := Graph.classify_whiff(samples)
	return {
		"move": move_name,
		"result": "whiff",
		"frame": _frame - start_frame,
		"spacing_x": _spacing().x,
		"spacing_y": _spacing().y,
		"min_spacing_x": min_spacing_x,
		"defender_state": _leaf_name(p2),
		"defender_hurt": false,
		"defender_was_hurt": defender_was_hurt,
		"damage": 0,
		"motivo": String(classified["motivo"]),
		"folga_x": float(classified["folga_x"]),
		"folga_y": float(classified["folga_y"]),
		"samples": samples.size(),
	}

func _has_live_projectile() -> bool:
	var stack: Array = [cena]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is HadoukenProjectile:
			var proj_hit = node.hitbox_component()
			if proj_hit != null and proj_hit.fighter == p1 \
					and proj_hit.is_active():
				return true
		for child in node.get_children():
			stack.append(child)
	return false

# Tenta cancelar pro proximo golpe no frame mais cedo possivel.
# Retorna {ok, tipo: cancel/link/recusado, frame, spacing_x}.
func _try_cancel_to(move_name: String, defender_block: bool) -> Dictionary:
	var target := _state(p1, move_name)
	var cancel = p1.get_component("CancelComponent")
	var start_frame := _frame
	for i in 300:
		var from_leaf := _leaf(p1)
		if from_leaf != null and int(from_leaf.cancel_tier_dim) >= 1:
			if cancel.can_cancel(from_leaf, target):
				cancel.register_cancel(from_leaf, target)
				p1.root_fsm.change_state(move_name, {})
				if _leaf_name(p1) == move_name:
					return {"ok": true, "tipo": "cancel",
						"frame": _frame - start_frame,
						"spacing_x": _spacing().x,
						"spacing_y": _spacing().y}
				return {"ok": false, "tipo": "recusado_gate",
					"frame": _frame - start_frame,
					"spacing_x": _spacing().x,
					"spacing_y": _spacing().y}
		elif from_leaf != null and int(from_leaf.cancel_tier_dim) == 0:
			# Atacante voltou ao neutro antes do cancel: o proximo
			# golpe entra como link, nao cancel.
			if _enter_move(move_name):
				return {"ok": true, "tipo": "link",
					"frame": _frame - start_frame,
					"spacing_x": _spacing().x,
					"spacing_y": _spacing().y}
			return {"ok": false, "tipo": "recusado_gate",
				"frame": _frame - start_frame,
				"spacing_x": _spacing().x,
				"spacing_y": _spacing().y}
		if "Hurt" in _tags(p1):
			break
		await _step(defender_block)
	return {"ok": false, "tipo": "recusado",
		"frame": _frame - start_frame,
		"spacing_x": _spacing().x, "spacing_y": _spacing().y}

# Executa uma rota (lista de golpes) numa distancia/altura.
# Retorna {route, distance, height, elos:[...], verdict}.
# verdict: combo (todos hit com defensor em hitstun), conectou_
# sem_combo, block, quebrou_no_elo_N.
func run_route(route: Array, distance: float, height: float = 0.0,
		defender_block: bool = false) -> Dictionary:
	reset_trial(distance, height)
	# Assentamento de 2 frames + reset de novo nas posicoes
	# exatas: sem isso, flag de chao/estado da tentativa anterior
	# (ex.: pouso do shoryuken) derruba o golpe de abertura no
	# primeiro frame e o diagnostico depende da ordem.
	await _step(defender_block)
	await _step(defender_block)
	reset_trial(distance, height)
	var elos: Array = []
	var verdict := "combo"
	for index in route.size():
		var move_name := String(route[index])
		var transition := {}
		if index == 0:
			if not _enter_move(move_name):
				elos.append({"move": move_name, "result": "recusado",
					"motivo": "nao_entrou"})
				verdict = "quebrou_no_elo_1"
				break
		else:
			transition = await _try_cancel_to(move_name, defender_block)
			if not bool(transition["ok"]):
				elos.append({"move": move_name, "result": "recusado",
					"motivo": String(transition["tipo"]),
					"transition": transition})
				verdict = "quebrou_no_elo_%d" % (index + 1)
				break
		var elo := await _wait_contact(move_name, defender_block)
		elo["transition"] = transition
		elos.append(elo)
		if String(elo["result"]) == "whiff":
			verdict = "quebrou_no_elo_%d" % (index + 1)
			break
		if String(elo["result"]) == "block":
			verdict = "block"
			# Continua: rota em block tambem interessa (pressao).
			continue
		if index > 0 and not bool(elo["defender_was_hurt"]):
			verdict = "conectou_sem_combo"
	return {"route": route.duplicate(), "distance": distance,
		"height": height, "block": defender_block, "elos": elos,
		"verdict": verdict}

func _is_air_move(move_name: String) -> bool:
	return move_name.begins_with("Air")

# Amostragem completa declarada. Retorna o relatorio estruturado.
func run_sampling(quick: bool = false) -> Dictionary:
	var project := Graph.collect_project()
	var report := {"characters": {}, "quick": quick}
	var roster: Array = []
	for path in BalanceSim.discover_roster_paths():
		var data = load(path)
		roster.append(String(data.character_id))
	for attacker_index in roster.size():
		var attacker_id := String(roster[attacker_index])
		var defender_index := (attacker_index + 1) % roster.size()
		sim._apply_characters(attacker_index, defender_index)
		for i in 3:
			await _step(false)
		var graph: Dictionary = \
			project["characters"][attacker_id]["graph"]
		var entry := {"defender": String(roster[defender_index]),
			"routes": [], "sweep": [], "air_sweep": [],
			"trials": [], "block_sample": []}
		# Rotas de hit profundidade 2 (todas, salvo quick).
		if not quick:
			for edge in graph["edges"]["hit"]:
				if not bool(edge.get("executable", true)):
					continue
				var from_name := String(edge["from"])
				var height := AIR_HEIGHT if _is_air_move(from_name) \
					else 0.0
				var result := await run_route(
					[from_name, String(edge["to"])],
					ROUTE_DISTANCE, height)
				result["category"] = String(edge["category"])
				entry["routes"].append(result)
		# Varredura de distancia do golpe de abertura (chao).
		for move in graph["nodes"]:
			var move_name := String(move["name"])
			if _is_air_move(move_name):
				continue
			for distance in SWEEP_DISTANCES:
				var result := await run_route([move_name], distance)
				entry["sweep"].append(result)
		# Varredura de altura dos aereos.
		for move in graph["nodes"]:
			var move_name := String(move["name"])
			if not _is_air_move(move_name):
				continue
			for height in AIR_HEIGHTS:
				var result := await run_route([move_name],
					ROUTE_DISTANCE, height)
				entry["air_sweep"].append(result)
		# Rotas dos Combo Trials (profundidade 3) em 2 distancias.
		for i in range(1, 4):
			var trial = load("res://data/trials/%s_%d.tres"
				% [attacker_id, i])
			if trial == null:
				continue
			for distance in TRIAL_DISTANCES:
				var result := await run_route(
					Array(trial.steps), distance)
				result["trial"] = String(trial.title)
				entry["trials"].append(result)
		# Amostra em block: abertura contra defensor bloqueando.
		for move_name in ["StandLightPunch", "StandHeavyPunch",
				"CrouchLightKick", "StandHadoukenLight"]:
			var result := await run_route([move_name],
				ROUTE_DISTANCE, 0.0, true)
			entry["block_sample"].append(result)
		report["characters"][attacker_id] = entry
	return report

# ---------- relatorio legivel ----------

static func _route_text(route: Array) -> String:
	return " -> ".join(route)

static func _elo_text(elo: Dictionary) -> String:
	var move_name := String(elo["move"])
	match String(elo["result"]):
		"hit":
			var combo_note := ""
			if elo.has("transition") \
					and not elo["transition"].is_empty():
				combo_note = " [%s no frame +%d, espacamento %dpx]" % [
					String(elo["transition"]["tipo"]),
					int(elo["transition"]["frame"]),
					int(round(float(elo["transition"]["spacing_x"])))]
				if not bool(elo.get("defender_was_hurt", true)):
					combo_note += " defensor ja livre"
			return "%s pegou (frame %d, espacamento %dpx, dano %d)%s" % [
				move_name, int(elo["frame"]),
				int(round(float(elo["spacing_x"]))),
				int(elo["damage"]), combo_note]
		"block":
			return "%s bloqueado (frame %d, espacamento %dpx)" % [
				move_name, int(elo["frame"]),
				int(round(float(elo["spacing_x"])))]
		"recusado":
			return "%s recusado (%s)" % [move_name,
				String(elo.get("motivo", ""))]
		_:
			var motivo := String(elo.get("motivo", "whiff"))
			var detail := ""
			if motivo == "muito_separado":
				detail = "faltaram %dpx pra hitbox encostar" \
					% int(round(float(elo["folga_x"])))
			elif motivo == "perto_demais":
				detail = "hitbox passou %dpx do defensor" \
					% int(round(absf(float(elo["folga_x"]))))
			elif motivo == "passou_por_baixo":
				detail = "hitbox passou %dpx por cima da hurtbox" \
					% int(round(float(elo["folga_y"])))
			elif motivo == "sem_alcance_vertical":
				detail = "hitbox ficou %dpx abaixo da hurtbox" \
					% int(round(float(elo["folga_y"])))
			elif motivo == "sem_ativacao":
				detail = "golpe terminou/pousou antes de ativar"
			elif motivo == "sobreposicao_sem_contato":
				detail = "caixas sobrepuseram sem contato " \
					+ "(regra de contato barrou)"
			return "%s whiff: %s (%s; espacamento final %dpx)" % [
				move_name, motivo, detail,
				int(round(float(elo["spacing_x"])))]

static func format_report(report: Dictionary) -> String:
	var lines: Array = []
	lines.append("# Testador de combos existentes (grafo de cancels)")
	lines.append("")
	lines.append("Gerado por `tools/combo_tester.gd` executando as "
		+ "rotas do grafo (`tools/combo_graph.gd`) na simulacao "
		+ "real: caixas, fisica, hitstun e politica de cancel de "
		+ "verdade. Entra direto nos estados (sem motion/charge de "
		+ "input), cancel no frame mais cedo apos o contato, "
		+ "defensor parado salvo na amostra de block. Nao cria "
		+ "combo novo: so diagnostica os que ja existem. Regenere "
		+ "com `godot --headless --fixed-fps 600 --path . --script "
		+ "res://tools/run_combo_tester.gd -- "
		+ "--out=docs/testador-de-combos.md`.")
	lines.append("")
	var ids: Array = report["characters"].keys()
	ids.sort()
	for attacker_id in ids:
		var entry: Dictionary = report["characters"][attacker_id]
		lines.append("## %s atacando %s" % [String(attacker_id),
			String(entry["defender"])])
		lines.append("")
		var routes: Array = entry["routes"]
		if not routes.is_empty():
			var combos := 0
			var sem_combo := 0
			var quebradas := 0
			for result in routes:
				match String(result["verdict"]):
					"combo": combos += 1
					"conectou_sem_combo": sem_combo += 1
					_: quebradas += 1
			lines.append("Rotas executaveis de hit profundidade 2 a %dpx "
				% int(ROUTE_DISTANCE)
				+ "(aereas a %dpx de altura): %d rotas, %d combos "
				% [int(AIR_HEIGHT), routes.size(), combos]
				+ "de verdade, %d conectaram sem ser combo "
				% sem_combo
				+ "(defensor ja livre), %d quebraram."
				% quebradas)
			lines.append("")
			lines.append("### Rotas que pegam (combo de verdade)")
			lines.append("")
			for result in routes:
				if String(result["verdict"]) == "combo":
					lines.append("- %s: %s" % [
						_route_text(result["route"]),
						"; ".join(result["elos"].map(
							func(e): return _elo_text(e)))])
			lines.append("")
			lines.append("### Rotas que conectam mas nao sao combo")
			lines.append("")
			var any_sem := false
			for result in routes:
				if String(result["verdict"]) == "conectou_sem_combo":
					any_sem = true
					lines.append("- %s: %s" % [
						_route_text(result["route"]),
						"; ".join(result["elos"].map(
							func(e): return _elo_text(e)))])
			if not any_sem:
				lines.append("- nenhuma")
			lines.append("")
			lines.append("### Rotas que quebram (diagnostico)")
			lines.append("")
			for result in routes:
				if String(result["verdict"]).begins_with("quebrou"):
					lines.append("- %s: %s" % [
						_route_text(result["route"]),
						"; ".join(result["elos"].map(
							func(e): return _elo_text(e)))])
			lines.append("")
		lines.append("### Varredura de distancia do golpe de abertura")
		lines.append("")
		lines.append("Distancia inicial entre origens; pegou = "
			+ "contato limpo no defensor parado.")
		lines.append("")
		var sweep_by_move: Dictionary = {}
		for result in entry["sweep"]:
			var move_name := String(result["route"][0])
			if not sweep_by_move.has(move_name):
				sweep_by_move[move_name] = []
			sweep_by_move[move_name].append(result)
		var sweep_names: Array = sweep_by_move.keys()
		sweep_names.sort()
		for move_name in sweep_names:
			var parts: Array = []
			for result in sweep_by_move[move_name]:
				var elo: Dictionary = result["elos"][0]
				if String(elo["result"]) == "hit":
					parts.append("%dpx pegou" % int(result["distance"]))
				else:
					parts.append("%dpx %s" % [int(result["distance"]),
						String(elo.get("motivo", "whiff"))])
			lines.append("- %s: %s" % [String(move_name),
				"; ".join(parts)])
		lines.append("")
		lines.append("### Varredura de altura dos aereos a %dpx"
			% int(ROUTE_DISTANCE))
		lines.append("")
		var air_by_move: Dictionary = {}
		for result in entry["air_sweep"]:
			var move_name := String(result["route"][0])
			if not air_by_move.has(move_name):
				air_by_move[move_name] = []
			air_by_move[move_name].append(result)
		var air_names: Array = air_by_move.keys()
		air_names.sort()
		for move_name in air_names:
			var parts: Array = []
			for result in air_by_move[move_name]:
				var elo: Dictionary = result["elos"][0]
				if String(elo["result"]) == "hit":
					parts.append("altura %dpx pegou"
						% int(result["height"]))
				else:
					parts.append("altura %dpx %s"
						% [int(result["height"]),
							String(elo.get("motivo", "whiff"))])
			lines.append("- %s: %s" % [String(move_name),
				"; ".join(parts)])
		lines.append("")
		lines.append("### Combo Trials executados")
		lines.append("")
		for result in entry["trials"]:
			lines.append("- %s (%s) a %dpx: %s — %s" % [
				String(result.get("trial", "")),
				_route_text(result["route"]),
				int(result["distance"]),
				String(result["verdict"]),
				"; ".join(result["elos"].map(
					func(e): return _elo_text(e)))])
		lines.append("")
		lines.append("### Amostra contra defensor bloqueando em pe")
		lines.append("")
		for result in entry["block_sample"]:
			lines.append("- %s a %dpx: %s" % [
				_route_text(result["route"]),
				int(result["distance"]),
				"; ".join(result["elos"].map(
					func(e): return _elo_text(e)))])
		lines.append("")
	return "\n".join(lines)

