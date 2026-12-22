extends SceneTree

# Validador estatico da prioridade de transicao declarada (ideia do
# SunForce, aprovada em 2026-12-22).
#
# No padrao dos outros validadores: so le dado, nao muda comportamento.
# Confere data/priority/transition_priority.tres contra a cena do
# lutador: todo move da MoveList e todo estado da FSM precisam estar
# declarados exatamente uma vez (move_order/state_order), e a tabela
# nao pode citar nome que nao existe na cena. Irmaos com assinatura
# dimensional identica (empate garantido de score) sao listados como
# nota: o desempate deles e a ordem declarada, nao a cena.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_priority.gd
# Saida: 0 = sem erros (avisos/notas permitidos); 1 = erros.
#
# Uso ao adicionar move/estado novo: declare o nome no .tres, na
# posicao de prioridade desejada, e rode isto antes de jogar.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PRIORITY_PATH := "res://data/priority/transition_priority.tres"
const DIMS := ["stance_dim", "strength_dim", "direction_dim", "type_dim",
	"proximity_dim", "react_dim"]

# ---------- logica pura (testavel sem filesystem) ----------

# move_order/state_order: nomes declarados, em ordem de prioridade.
# move_names/state_names: nomes que existem na cena.
# siblings: Array de {parent, name, signature} dos estados da FSM.
static func validate_data(move_order: Array, state_order: Array,
		move_names: Array, state_names: Array,
		siblings: Array = []) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	_check_table("move_order", move_order, move_names, "move", errors)
	_check_table("state_order", state_order, state_names, "estado", errors)

	# Empates garantidos: irmaos com a mesma assinatura dimensional
	# sempre empatam no score; quem vence e o primeiro declarado.
	var by_signature: Dictionary = {}
	for entry in siblings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var key := String(entry.get("parent", "")) + "|" \
			+ String(entry.get("signature", ""))
		if not by_signature.has(key):
			by_signature[key] = []
		by_signature[key].append(String(entry.get("name", "")))
	for key in by_signature.keys():
		var group: Array = by_signature[key]
		if group.size() > 1:
			var declared: Array = []
			for state_name in state_order:
				if String(state_name) in group:
					declared.append(String(state_name))
			notes.append("empate dimensional entre irmaos %s: desempate "
				% str(group) + "pela ordem declarada %s" % str(declared))
	return {"errors": errors, "warnings": warnings, "notes": notes,
		"moves": move_names.size(), "states": state_names.size()}

static func _check_table(table: String, order: Array, scene_names: Array,
		kind: String, errors: Array) -> void:
	if order.is_empty():
		errors.append("%s vazia: nenhuma prioridade declarada" % table)
	var seen: Dictionary = {}
	for raw in order:
		var entry_name := String(raw).strip_edges()
		if entry_name.is_empty():
			errors.append("%s tem nome vazio" % table)
			continue
		if seen.has(entry_name):
			errors.append("%s declara %s duplicado: %s"
				% [table, kind, entry_name])
		seen[entry_name] = true
		if not entry_name in scene_names:
			errors.append("%s cita %s inexistente na cena: %s"
				% [table, kind, entry_name])
	for raw in scene_names:
		var scene_name := String(raw)
		if not seen.has(scene_name):
			errors.append("%s sem prioridade declarada em %s: %s"
				% [kind, table, scene_name])

static func format_report(result: Dictionary) -> String:
	var lines: Array = []
	lines.append("VALIDADOR DE PRIORIDADE DE TRANSICAO DECLARADA")
	lines.append("moves conferidos: %d | estados conferidos: %d"
		% [int(result.get("moves", 0)), int(result.get("states", 0))])
	var errors: Array = result.get("errors", [])
	var warnings: Array = result.get("warnings", [])
	var notes: Array = result.get("notes", [])
	lines.append("ERROS (%d):" % errors.size())
	for e in errors:
		lines.append("  [ERRO] " + String(e))
	lines.append("AVISOS (%d):" % warnings.size())
	for w in warnings:
		lines.append("  [AVISO] " + String(w))
	lines.append("NOTAS (%d):" % notes.size())
	for n in notes:
		lines.append("  [NOTA] " + String(n))
	if errors.is_empty():
		lines.append("RESULTADO: prioridade declarada valida.")
	else:
		lines.append("RESULTADO: prioridade declarada INVALIDA, "
			+ "corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func _find_named(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for child in node.get_children():
		var found := _find_named(child, node_name)
		if found != null:
			return found
	return null

# Dimensao efetiva: valor da cena; se "any", a atribuicao no script
# do estado (varios estados setam as dimensoes em _init/_ready).
static func _dim_value(node: Node, dim: String) -> String:
	if not dim in node:
		return "?"
	var value := String(node.get(dim))
	if value != "any":
		return value
	var script = node.get_script()
	if script == null or String(script.resource_path).is_empty():
		return value
	var regex := RegEx.new()
	if regex.compile("(?m)^\\s*" + dim + "\\s*=\\s*\"([^\"]*)\"") != OK:
		return value
	var found := regex.search(
		FileAccess.get_file_as_string(String(script.resource_path)))
	return found.get_string(1) if found != null else value

static func _collect_states(node: Node, state_names: Array,
		siblings: Array) -> void:
	for child in node.get_children():
		state_names.append(String(child.name))
		var parts: Array = []
		for dim in DIMS:
			parts.append(_dim_value(child, dim))
		siblings.append({"parent": String(node.name),
			"name": String(child.name), "signature": "/".join(parts)})
		_collect_states(child, state_names, siblings)

static func validate_project() -> Dictionary:
	var priority = load(PRIORITY_PATH)
	if priority == null:
		return {"errors": ["prioridade declarada nao carregou: "
			+ PRIORITY_PATH], "warnings": [], "notes": [],
			"moves": 0, "states": 0}
	var scene = load(PLAYER_SCENE)
	if scene == null:
		return {"errors": ["cena do lutador nao carregou: " + PLAYER_SCENE],
			"warnings": [], "notes": [], "moves": 0, "states": 0}
	var player = scene.instantiate()
	var move_list := _find_named(player, "MoveList")
	var root_fsm := _find_named(player, "StateMachine")
	if move_list == null or root_fsm == null:
		player.free()
		return {"errors": ["MoveList ou StateMachine nao encontrados "
			+ "na cena do lutador"], "warnings": [], "notes": [],
			"moves": 0, "states": 0}
	var move_names: Array = []
	for child in move_list.get_children():
		move_names.append(String(child.name))
	var state_names: Array = []
	var siblings: Array = []
	_collect_states(root_fsm, state_names, siblings)
	player.free()
	return validate_data(Array(priority.move_order),
		Array(priority.state_order), move_names, state_names, siblings)

func _init() -> void:
	if OS.get_cmdline_user_args().has("--from-test"):
		return
	var result := validate_project()
	print(format_report(result))
	quit(1 if not result["errors"].is_empty() else 0)
