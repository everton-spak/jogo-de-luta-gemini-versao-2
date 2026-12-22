extends SceneTree
# Prioridade de transicao declarada em dados (SunForce, 2026-12-22):
# a ordem de avaliacao dos moves e o desempate do roteador dimensional
# moram em data/priority/transition_priority.tres, nao na ordem dos
# filhos na cena. Este teste trava a ordem atual (623 antes de 236
# etc.), prova que reordenar a entrada nao muda quem vence e confere
# o validador (faltando/duplicado/desconhecido = erro).
# Rode: godot --headless --path . --script res://tests/test_prioridade_transicao.gd
const Validator := preload("res://tools/validate_priority.gd")
const PriorityDataScript := preload("res://data/priority/TransitionPriorityData.gd")
const PRIORITY := preload("res://data/priority/transition_priority.tres")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _has(items: Array, fragment: String) -> bool:
	for item in items:
		if String(item).contains(fragment):
			return true
	return false

func _rank(order: PackedStringArray, node_name: String) -> int:
	return PriorityDataScript.rank_in(order, node_name)

func _init() -> void:
	var moves: PackedStringArray = PRIORITY.move_order
	var states: PackedStringArray = PRIORITY.state_order

	# Ordem efetiva anterior, travada: flash do Zoner e pulo na
	# frente, 623 antes de 236, compostos antes dos normais.
	check(_rank(moves, "ZonerFlashMove") == 0,
		"ZonerFlashMove e o primeiro avaliado (vence o pulo)")
	check(_rank(moves, "JumpMove") == 1,
		"JumpMove em seguida (instant air attack)")
	check(_rank(moves, "ShoryukenMove") < _rank(moves, "HadoukenMove"),
		"623 (ShoryukenMove) antes de 236 (HadoukenMove)")
	check(_rank(moves, "HadoukenMove") < _rank(moves, "JoudanMove")
		and _rank(moves, "JoudanMove") < _rank(moves, "TatsumakiMove"),
		"motions na ordem declarada: hadouken, joudan, tatsumaki")
	check(_rank(moves, "MeterChargeMove") < _rank(moves, "ZonerBlastMove"),
		"HK+HP continua charge de medidor antes do blast do Zoner")
	check(_rank(moves, "ThrowMove") < _rank(moves, "NormalMoves"),
		"throw composto antes dos normais")
	check(_rank(moves, "NormalMoves") < _rank(moves, "CrouchMove"),
		"normais antes do crouch")

	# Desempate da FSM: ordem dos grupos e dos irmaos como na cena.
	check(_rank(states, "MovementStateMachine")
		< _rank(states, "AttackStateMachine")
		and _rank(states, "AttackStateMachine") < _rank(states, "HurtFSM")
		and _rank(states, "HurtFSM") < _rank(states, "KnockdownFSM"),
		"grupos da FSM na ordem declarada: movimento, ataque, hurt, knockdown")
	check(_rank(states, "ShoryukenHeavy") < _rank(states, "ShoryukenLight"),
		"irmaos do ShoryukenFSM na ordem declarada anterior")
	check(states.size() == 68, "68 estados declarados (%d)" % states.size())
	check(moves.size() == 16, "16 moves declarados (%d)" % moves.size())

	# Reordenar a entrada (cena) nao muda a ordem de avaliacao.
	var nodes: Array = []
	for node_name in ["CrouchMove", "NormalMoves", "HadoukenMove",
			"ShoryukenMove", "JumpMove", "ZonerFlashMove"]:
		var n := Node.new()
		n.name = node_name
		nodes.append(n)
	var ordered := PriorityDataScript.ordered_nodes(nodes, moves)
	var names: Array = []
	for n in ordered:
		names.append(String(n.name))
	check(names == ["ZonerFlashMove", "JumpMove", "ShoryukenMove",
		"HadoukenMove", "NormalMoves", "CrouchMove"],
		"entrada reordenada sai na ordem declarada (%s)" % str(names))
	# Nao declarado vai pro fim, sem travar (validador e quem acusa).
	var stray := Node.new()
	stray.name = "MoveNovoSemDeclaracao"
	var with_stray := PriorityDataScript.ordered_nodes(
		[stray, ordered[0]], moves)
	check(String(with_stray[1].name) == "MoveNovoSemDeclaracao",
		"move nao declarado cai pro fim da avaliacao")
	stray.free()
	for n in nodes:
		n.free()

	# Validador puro: faltando, duplicado e desconhecido sao erros.
	var ok := Validator.validate_data(["A", "B"], ["S1", "S2"],
		["B", "A"], ["S2", "S1"])
	check(ok["errors"].is_empty(),
		"dado valido passa sem erros (%s)" % str(ok["errors"]))
	var missing := Validator.validate_data(["A"], ["S1"], ["A", "B"], ["S1"])
	check(_has(missing["errors"], "sem prioridade declarada"),
		"move sem prioridade declarada e erro")
	var missing_state := Validator.validate_data(["A"], ["S1"],
		["A"], ["S1", "S2"])
	check(_has(missing_state["errors"], "estado sem prioridade"),
		"estado sem prioridade declarada e erro")
	var dup := Validator.validate_data(["A", "A"], ["S1"], ["A"], ["S1"])
	check(_has(dup["errors"], "duplicado"),
		"nome duplicado na tabela e erro")
	var unknown := Validator.validate_data(["A", "Fantasma"], ["S1"],
		["A"], ["S1"])
	check(_has(unknown["errors"], "inexistente na cena"),
		"nome desconhecido na tabela e erro")

	# Empate dimensional entre irmaos vira nota com o desempate.
	var tie := Validator.validate_data(["A"], ["S1", "S2"], ["A"],
		["S1", "S2"], [
			{"parent": "P", "name": "S1", "signature": "ground/light"},
			{"parent": "P", "name": "S2", "signature": "ground/light"},
		])
	check(_has(tie["notes"], "empate dimensional"),
		"empate dimensional entre irmaos e apontado")

	# Projeto real: tabela confere com a cena, sem erros.
	var project := Validator.validate_project()
	check(project["errors"].is_empty(),
		"projeto real valido (%s)" % str(project["errors"]))
	check(int(project["moves"]) == 16 and int(project["states"]) == 68,
		"cena confere: 16 moves, 68 estados")

	print("TESTE PRIORIDADE TRANSICAO: %d checagens, %d falhas"
		% [total, falhas])
	quit(1 if falhas > 0 else 0)
