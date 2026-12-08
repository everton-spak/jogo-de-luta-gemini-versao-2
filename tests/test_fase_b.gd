extends SceneTree

## Fase B - testes de regressao headless da versao 2.
## Rodar na raiz do projeto:
## godot --headless --path . --script res://tests/test_fase_b.gd
##
## Saida: "TESTE FASE B OK" e codigo 0, ou lista de falhas e codigo 1.

var _failures: Array[String] = []
var _checks: int = 0

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("[OK] ", label)
	else:
		_failures.append(label)
		printerr("[FALHOU] ", label)

func _init() -> void:
	_run()

func _run() -> void:
	var scene := load("res://scenes/cenario.tscn") as PackedScene
	_check(scene != null, "cena cenario.tscn carrega")
	if scene == null:
		_finish()
		return

	var root_node := scene.instantiate()
	get_root().add_child(root_node)

	# Fighter espera 1 physics frame para ligar a FSM; MatchManager espera 2.
	for i in 12:
		await physics_frame

	var p1 := root_node.get_node_or_null("Player1")
	var p2 := root_node.get_node_or_null("Opponent")
	_check(p1 != null, "Player1 existe na cena")
	_check(p2 != null, "Opponent existe na cena")
	if p1 == null:
		_finish()
		return

	_check(bool(p1.get("_is_ready_to_fight")), "Player1 ligou a FSM")
	var fsm = p1.get("root_fsm")
	_check(fsm != null, "Player1 tem root_fsm")
	if fsm == null:
		_finish()
		return

	var state_map: Dictionary = fsm.get("_global_state_map")
	_check(state_map.size() >= 60, "mapa global de estados montado (%d estados)" % state_map.size())

	# --- Roteamento dimensional por postura ---
	_check_leaf(fsm, {"type": "hadouken", "strength": "light", "stance": "crouch"},
		"CrouchHadoukenLight", "especial agachado roteia para CrouchHadoukenLight")
	_check_leaf(fsm, {"type": "hadouken", "strength": "light", "stance": "ground"},
		"StandHadoukenLight", "especial em pe roteia para StandHadoukenLight")
	_check_leaf(fsm, {"type": "hadouken", "strength": "heavy", "stance": "air"},
		"AirHadoukenHeavy", "especial aereo roteia para AirHadoukenHeavy")
	_check_leaf(fsm, {"type": "shoryuken", "strength": "light", "stance": "ground"},
		"ShoryukenLight", "shoryuken roteia para ShoryukenLight")

	# --- Prioridade de input: 623 nao pode virar hadouken ---
	var buffer = p1.get_component("InputBufferComponent")
	_check(buffer != null, "Player1 tem InputBufferComponent")
	if buffer != null and buffer.history != null:
		buffer.history._buffer.clear()
		for entry in ["F", "D", "DF", "punch_light"]:
			buffer.history._add_to_buffer(entry)
		var tags: Array[String] = []
		tags.assign(fsm.get_tags())
		if not ("Cancellable" in tags):
			tags.append("Cancellable")
		var result: Dictionary = buffer.check_special_moves(tags)
		var query: Dictionary = result.get("query", {})
		_check(String(query.get("type", "")) == "shoryuken",
			"623 tem prioridade sobre hadouken (query=%s)" % str(query))

	# --- Regras de cancelamento ---
	var cancel = p1.get_component("CancelComponent")
	_check(cancel != null, "Player1 tem CancelComponent")
	var normal = fsm.find_state_recursive("StandLightPunch")
	var special = fsm.find_state_recursive("StandHadoukenLight")
	_check(normal != null, "estado StandLightPunch existe")
	_check(special != null, "estado StandHadoukenLight existe")
	if cancel != null and normal != null and special != null:
		_check(cancel.can_cancel(normal, special),
			"cancel normal -> special permitido")
		_check(not cancel.can_cancel(special, normal),
			"cancel special -> normal barrado")

	# --- Partida ---
	var match_manager := root_node.get_node_or_null("MatchManager")
	_check(match_manager != null, "MatchManager existe na cena")

	_finish()

func _check_leaf(fsm, query: Dictionary, expected_name: String, label: String) -> void:
	var leaf = fsm._simulate_leaf_routing(query)
	var leaf_name := String(leaf.name) if leaf != null else "<null>"
	_check(leaf_name == expected_name, "%s (veio %s)" % [label, leaf_name])

func _finish() -> void:
	print("Checagens: ", _checks, " | Falhas: ", _failures.size())
	if _failures.is_empty():
		print("TESTE FASE B OK")
		quit(0)
	else:
		for failure in _failures:
			printerr("FALHOU: ", failure)
		quit(1)
