extends SceneTree

# Validador estatico das stances de combate declaradas
# (ideia do Black Trigram, aprovada em 2026-12-23).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere a declaracao de stances de cada
# personagem (CharacterData) contra a cena do lutador:
# stance inicial existente, pool so com golpes folha de
# ataque reais, nenhuma stance vazia, todo golpe de ataque
# declarado em alguma stance ou como universal, e estados
# de troca existentes.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_stances.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.
#
# Uso ao criar lutador de postura: declare as stances no
# .tres e rode isto antes de jogar. Golpe fora de qualquer
# pool nunca sairia em partida; aqui ele aparece como erro.

const PLAYER_SCENE := "res://scenes/player.tscn"
const CHARACTERS_DIR := "res://data/characters"

# ---------- logica pura (testavel sem filesystem) ----------

# characters: Array de Dictionary {character_id, initial_stance,
#   stances: {id: {name, moves}}, universal_moves, switch_states}.
# move_names: golpes folha de ataque que existem na cena.
# state_names: todos os estados que existem na cena.
static func validate_data(characters: Array, move_names: Array,
		state_names: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("personagem invalido (nao e um objeto)")
			continue
		var cid := String(entry.get("character_id", "?"))
		var stances = entry.get("stances", {})
		if typeof(stances) != TYPE_DICTIONARY or stances.is_empty():
			errors.append("%s: nenhuma stance declarada" % cid)
			continue
		var initial := String(entry.get("initial_stance", ""))
		if not stances.has(initial):
			errors.append("%s: stance inicial inexistente: %s"
				% [cid, initial])
		var universal: Array = entry.get("universal_moves", []) \
			if typeof(entry.get("universal_moves", [])) == TYPE_ARRAY \
			else []
		var declared: Dictionary = {}
		for move_name in universal:
			var nome := String(move_name)
			if not nome in move_names:
				errors.append("%s: golpe universal inexistente: %s"
					% [cid, nome])
			declared[nome] = true
		for stance_id in stances.keys():
			var def = stances[stance_id]
			if typeof(def) != TYPE_DICTIONARY:
				errors.append("%s/%s: definicao de stance invalida"
					% [cid, String(stance_id)])
				continue
			var pool = def.get("moves", [])
			if typeof(pool) != TYPE_ARRAY or pool.is_empty():
				errors.append("%s/%s: stance vazia (pool sem golpes)"
					% [cid, String(stance_id)])
				continue
			var seen: Dictionary = {}
			for move_name in pool:
				var nome := String(move_name)
				if seen.has(nome):
					warnings.append("%s/%s: golpe repetido no pool: %s"
						% [cid, String(stance_id), nome])
				seen[nome] = true
				if not nome in move_names:
					errors.append(
						"%s/%s: golpe do pool inexistente: %s"
						% [cid, String(stance_id), nome])
				declared[nome] = true
		# Golpe de ataque fora de qualquer pool nunca sairia.
		for move_name in move_names:
			if not declared.has(String(move_name)):
				errors.append(
					"%s: golpe fora de qualquer pool de stance: %s"
					% [cid, String(move_name)])
		var switch_states: Array = entry.get("switch_states", []) \
			if typeof(entry.get("switch_states", [])) == TYPE_ARRAY \
			else []
		if stances.size() > 1 and switch_states.is_empty():
			errors.append(
				"%s: mais de uma stance sem estado de troca declarado"
				% cid)
		for state_name in switch_states:
			if not String(state_name) in state_names:
				errors.append("%s: estado de troca inexistente: %s"
					% [cid, String(state_name)])
		if stances.size() == 1:
			notes.append("%s: stance unica (%s), comportamento "
				% [cid, initial] + "identico ao de antes da dimensao")
	return {"errors": errors, "warnings": warnings, "notes": notes,
		"characters": characters.size(), "moves": move_names.size()}

static func format_report(result: Dictionary) -> String:
	var lines: Array = []
	lines.append("VALIDADOR DE STANCES DE COMBATE DECLARADAS")
	lines.append("personagens conferidos: %d | golpes folha: %d"
		% [int(result.get("characters", 0)),
			int(result.get("moves", 0))])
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
		lines.append("RESULTADO: stances declaradas validas.")
	else:
		lines.append("RESULTADO: stances declaradas INVALIDAS, "
			+ "corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func _script_int_assignment(node: Node, field: String) -> int:
	var script = node.get_script()
	if script == null or String(script.resource_path).is_empty():
		return 0
	var regex := RegEx.new()
	if regex.compile("(?m)^\\s*" + field + "\\s*=\\s*(-?\\d+)") != OK:
		return 0
	var found := regex.search(
		FileAccess.get_file_as_string(String(script.resource_path)))
	return int(found.get_string(1)) if found != null else 0

static func _collect(node: Node, move_names: Array,
		state_names: Array) -> void:
	for child in node.get_children():
		_collect(child, move_names, state_names)
	if not ("cancel_tier_dim" in node):
		return
	state_names.append(String(node.name))
	var tier := int(node.get("cancel_tier_dim"))
	if tier == 0:
		# Tier setado no _ready/_init do script; sem entrar na
		# arvore, le a atribuicao (validacao estatica mesmo).
		tier = _script_int_assignment(node, "cancel_tier_dim")
	if tier < 1 or tier > 4:
		return
	for child in node.get_children():
		if "cancel_tier_dim" in child:
			return # pasta da FSM, nao golpe folha
	move_names.append(String(node.name))

static func validate_project() -> Dictionary:
	var scene = load(PLAYER_SCENE)
	if scene == null:
		return {"errors": ["cena do lutador nao carregou: "
			+ PLAYER_SCENE], "warnings": [], "notes": [],
			"characters": 0, "moves": 0}
	var player = scene.instantiate()
	var move_names: Array = []
	var state_names: Array = []
	_collect(player, move_names, state_names)
	player.free()
	var characters: Array = []
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir:
		var files: Array = []
		for nome in dir.get_files():
			if nome.ends_with(".tres"):
				files.append(nome)
		files.sort()
		for nome in files:
			var data = load(CHARACTERS_DIR + "/" + nome)
			if data == null:
				characters.append({"character_id": nome,
					"initial_stance": "", "stances": {}})
				continue
			characters.append({
				"character_id": String(data.character_id),
				"initial_stance": String(data.initial_stance),
				"stances": data.stances,
				"universal_moves": data.stance_universal_moves,
				"switch_states": data.stance_switch_states,
			})
	return validate_data(characters, move_names, state_names)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
