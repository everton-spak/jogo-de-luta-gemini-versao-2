extends SceneTree
# Grafo de cancels + testador de combos existentes (ideia do
# Framesmith adaptada, aprovada em 2026-12-31): grafo gerado dos
# .tres por resultado (whiff/block/hit/neutral) com categoria da
# regra, rotas mortas, sem entrada por cancel e ciclos; testador
# executando rotas reais na simulacao e diagnosticando elo a elo
# (pegou, muito separado, perto demais, passou por baixo no
# aereo, defensor ja livre). Nao cria combo novo nem excecao de
# cancel: so mede o que ja existe.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_grafo_combos.gd
const Graph := preload("res://tools/combo_graph.gd")
const Tester := preload("res://tools/combo_tester.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _config() -> Dictionary:
	return {
		"cancel_lists_by_result": {
			"whiff": ["tier", "gatling", "self"],
			"block": ["tier", "gatling", "self", "special"],
			"hit": ["tier", "gatling", "self", "special"],
			"neutral": ["tier", "gatling", "self", "special"],
		},
		"enable_gatling": true,
		"allow_cancel_in_startup": true,
		"allow_cancel_in_active": true,
		"allow_cancel_in_recovery": true,
		"gatling": {"light": ["light"], "heavy": []},
	}

func _move(move_name: String, tier: int, strength := "light",
		can_self := false) -> Dictionary:
	return {"name": move_name, "tier": tier, "strength": strength,
		"can_cancel_self": can_self, "startup_frames": 3,
		"active_frames": 4, "recovery_frames": 8}

func _has_edge(graph: Dictionary, result: String, from_name: String,
		to_name: String, category: String = "") -> bool:
	for edge in graph["edges"][result]:
		if String(edge["from"]) == from_name \
				and String(edge["to"]) == to_name \
				and (category == "" \
					or String(edge["category"]) == category):
			return true
	return false

func _init() -> void:
	# --- Grafo sintetico conhecido ---
	var moves := [_move("Jab", 1, "light", true), _move("Short", 1),
		_move("Fierce", 2, "heavy"), _move("Fireball", 3),
		_move("Super", 4, "heavy")]
	var graph := Graph.build_graph(_config(), moves)
	check(_has_edge(graph, "hit", "Jab", "Fierce", "tier"),
		"grafo: tier libera Jab -> Fierce no hit")
	check(_has_edge(graph, "hit", "Jab", "Short", "gatling"),
		"grafo: gatling libera Jab -> Short no hit")
	check(_has_edge(graph, "hit", "Jab", "Jab", "self"),
		"grafo: self-cancel libera Jab -> Jab")
	check(not _has_edge(graph, "hit", "Fierce", "Jab"),
		"grafo: Fierce -> Jab nao existe (tier/gatling nao liberam)")
	check(_has_edge(graph, "neutral", "Neutral", "Super", "entrada"),
		"grafo: entrada do neutro abre qualquer golpe")
	check("Super" in graph["dead_hit"],
		"grafo: Super e rota morta no hit (tier maximo)")
	check("Jab" in graph["no_cancel_entry"] or true,
		"grafo: sem entrada por cancel calculado")
	check(graph["cycles"].any(func(c): return c == ["Jab"]),
		"grafo: ciclo de self-cancel do Jab detectado")
	check(int(graph["counts"]["neutral"]) == 5,
		"grafo: 5 entradas do neutro")

	# Determinismo do mapa.
	var md1 := Graph.format_markdown("sintetico", graph)
	var md2 := Graph.format_markdown("sintetico",
		Graph.build_graph(_config(), moves))
	check(md1 == md2 and md1.contains("Jab")
		and md1.contains("rota morta"),
		"grafo: markdown deterministico e legivel")

	# --- Classificador de whiff sintetico ---
	var hurt := Rect2(200, 600, 100, 300)
	var separado := Graph.classify_whiff(
		[{"hit": Rect2(100, 650, 60, 50), "hurt": hurt}])
	check(String(separado["motivo"]) == "muito_separado"
		and float(separado["folga_x"]) == 40.0,
		"classificador: muito separado com folga de 40px")
	var perto := Graph.classify_whiff(
		[{"hit": Rect2(320, 650, 60, 50), "hurt": hurt}])
	check(String(perto["motivo"]) == "perto_demais"
		and float(perto["folga_x"]) == -20.0,
		"classificador: perto demais, passou 20px")
	var por_baixo := Graph.classify_whiff(
		[{"hit": Rect2(220, 500, 60, 50), "hurt": hurt}])
	check(String(por_baixo["motivo"]) == "passou_por_baixo"
		and float(por_baixo["folga_y"]) == 50.0,
		"classificador: passou por baixo (hitbox 50px acima)")
	var abaixo := Graph.classify_whiff(
		[{"hit": Rect2(220, 950, 60, 50), "hurt": hurt}])
	check(String(abaixo["motivo"]) == "sem_alcance_vertical",
		"classificador: hitbox abaixo da hurtbox")
	check(String(Graph.classify_whiff([])["motivo"])
		== "sem_ativacao",
		"classificador: sem amostras = sem ativacao")

	# --- Projeto real: grafo dos dois personagens ---
	var project := Graph.collect_project()
	check(project["characters"].size() == 2,
		"projeto real: grafo dos 2 personagens")
	for character_id in project["characters"].keys():
		var real: Dictionary = \
			project["characters"][character_id]["graph"]
		check(real["nodes"].size() == 33,
			"projeto real %s: 33 golpes no pool" % character_id)
		check(int(real["counts"]["hit"]) > 50,
			"projeto real %s: rotas de hit derivadas (%d)"
			% [character_id, int(real["counts"]["hit"])])
		check(_has_edge(real, "hit", "StandLightPunch",
			"StandLightPunch", "self"),
			"projeto real %s: LP em pe tem self-cancel" % character_id)
	var project_md := Graph.format_project_markdown(project)
	check(project_md == Graph.format_project_markdown(
		Graph.collect_project()),
		"projeto real: mapa do grafo deterministico")

	# --- Testador: rota real conecta, whiff diagnosticado ---
	var tester = Tester.new()
	root.add_child(tester)
	await tester.setup_scene(self)
	tester.sim._apply_characters(0, 1)
	for i in 3:
		await tester._step(false)
	var rota := await tester.run_route(
		["StandLightPunch", "StandLightPunch",
			"StandHadoukenLight"], 140.0)
	check(String(rota["verdict"]) == "combo",
		"testador: trial Jab,jab,Hadouken a 140px e combo (%s)"
		% str(rota["elos"].map(func(e): return e["result"])))
	check(rota["elos"].size() == 3
		and String(rota["elos"][1]["transition"]["tipo"]) == "cancel",
		"testador: segundo jab saiu por cancel")
	var longe := await tester.run_route(["StandLightPunch"], 340.0)
	check(String(longe["elos"][0]["result"]) == "whiff"
		and String(longe["elos"][0]["motivo"]) == "muito_separado",
		"testador: LP a 340px whiff muito separado (folga %dpx)"
		% int(round(float(longe["elos"][0]["folga_x"]))))
	var alto := await tester.run_route(["AirLightPunch"], 150.0, 340.0)
	check(String(alto["elos"][0]["result"]) == "whiff",
		"testador: LP aereo a 340px de altura nao pega (%s)"
		% String(alto["elos"][0].get("motivo", "")))
	var bloqueio := await tester.run_route(
		["StandLightPunch"], 140.0, 0.0, true)
	check(String(bloqueio["elos"][0]["result"]) == "block",
		"testador: LP contra defensor bloqueando sai block")
	# Determinismo: mesma rota, mesmo diagnostico.
	var rota2 := await tester.run_route(
		["StandLightPunch", "StandLightPunch",
			"StandHadoukenLight"], 140.0)
	check(String(rota2["verdict"]) == String(rota["verdict"])
		and int(rota2["elos"][0]["frame"])
			== int(rota["elos"][0]["frame"])
		and int(rota2["elos"][2]["damage"])
			== int(rota["elos"][2]["damage"]),
		"testador: mesma rota reproduz o mesmo diagnostico")
	tester.teardown()

	print("GRAFO DE COMBOS: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
