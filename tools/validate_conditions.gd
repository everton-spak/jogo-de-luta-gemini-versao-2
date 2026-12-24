extends SceneTree

# Validador estatico das condicoes nomeadas com escopo
# (ideia do Fray, aprovada em 2026-12-24).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere a declaracao de condicoes de cada
# personagem (CharacterData.conditions = global,
# stance_condition_overrides = local por stance,
# condition_usage = pre-requisito x avanco):
# fonte valida, referencia (not/global e usage) existente,
# sobrescrita local so com "override": true declarado e
# stance existente, sem nome duplicado no uso.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_conditions.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const Registry := preload(
	"res://components/DimensionalFSM/ConditionRegistry.gd")
const CHARACTERS_DIR := "res://data/characters"

# ---------- logica pura (testavel sem filesystem) ----------

# characters: Array de Dictionary {character_id, conditions,
#   overrides, usage, stance_ids}.
static func validate_data(characters: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var total_conditions := 0
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("personagem invalido (nao e um objeto)")
			continue
		var cid := String(entry.get("character_id", "?"))
		var conditions = entry.get("conditions", {})
		if typeof(conditions) != TYPE_DICTIONARY \
				or conditions.is_empty():
			errors.append("%s: nenhuma condicao declarada" % cid)
			continue
		total_conditions += conditions.size()
		for cond_name in conditions.keys():
			_validate_def(cid, String(cond_name),
				conditions[cond_name], conditions, errors)
		# Sobrescrita local: stance existente, condicao
		# existente no global e "override": true declarado.
		var overrides = entry.get("overrides", {})
		if typeof(overrides) != TYPE_DICTIONARY:
			errors.append(
				"%s: overrides de condicao invalidos" % cid)
			overrides = {}
		var stance_ids: Array = entry.get("stance_ids", []) \
			if typeof(entry.get("stance_ids", [])) == TYPE_ARRAY \
			else []
		for stance_id in overrides.keys():
			if not String(stance_id) in stance_ids:
				errors.append(
					"%s: sobrescrita em stance inexistente: %s"
					% [cid, String(stance_id)])
			var por_stance = overrides[stance_id]
			if typeof(por_stance) != TYPE_DICTIONARY:
				errors.append("%s/%s: sobrescrita invalida"
					% [cid, String(stance_id)])
				continue
			for cond_name in por_stance.keys():
				var nome := String(cond_name)
				if not conditions.has(nome):
					errors.append(
						"%s/%s: sobrescrita de condicao "
						% [cid, String(stance_id)]
						+ "inexistente no global: " + nome)
				var def = por_stance[cond_name]
				if typeof(def) != TYPE_DICTIONARY \
						or not bool(def.get("override", false)):
					errors.append(
						"%s/%s: sombreamento nao declarado "
						% [cid, String(stance_id)]
						+ "(falta override=true): " + nome)
				else:
					_validate_def(cid + "/" + String(stance_id),
						nome, def, conditions, errors)
		# Uso: pre-requisito x avanco so referencia condicao
		# existente, sem repetir nome no mesmo papel nem nos dois.
		var usage = entry.get("usage", {})
		if typeof(usage) != TYPE_DICTIONARY:
			errors.append("%s: condition_usage invalido" % cid)
			usage = {}
		var seen: Dictionary = {}
		for role in ["prerequisite", "advance"]:
			var names = usage.get(role, [])
			if typeof(names) != TYPE_ARRAY:
				errors.append("%s: uso %s invalido" % [cid, role])
				continue
			for cond_name in names:
				var nome := String(cond_name)
				if not conditions.has(nome):
					errors.append(
						"%s: condicao desconhecida em %s: %s"
						% [cid, role, nome])
				if seen.has(nome):
					errors.append(
						"%s: condicao duplicada no uso: %s"
						% [cid, nome])
				seen[nome] = role
		for cond_name in conditions.keys():
			if not seen.has(String(cond_name)):
				warnings.append(
					"%s: condicao sem papel declarado: %s"
					% [cid, String(cond_name)])
		if overrides.is_empty():
			notes.append("%s: sem sobrescrita local, so escopo "
				% cid + "global")
	return {"errors": errors, "warnings": warnings, "notes": notes,
		"characters": characters.size(),
		"conditions": total_conditions}

static func _validate_def(owner: String, cond_name: String,
		def, conditions: Dictionary, errors: Array) -> void:
	if typeof(def) != TYPE_DICTIONARY:
		errors.append("%s: condicao invalida: %s"
			% [owner, cond_name])
		return
	var source := String(def.get("source", ""))
	if not source in Registry.SOURCES:
		errors.append("%s: fonte invalida em %s: %s"
			% [owner, cond_name, source])
		return
	if source in ["not", "global"]:
		var alvo := String(def.get("condition", ""))
		if not conditions.has(alvo):
			errors.append(
				"%s: condicao desconhecida referenciada "
				% owner + "em %s: %s" % [cond_name, alvo])
		if alvo == cond_name:
			errors.append("%s: condicao referencia a si mesma: %s"
				% [owner, cond_name])
	if source == "meter_at_least" \
			and float(def.get("amount", -1.0)) < 0.0:
		errors.append("%s: medidor sem amount valido: %s"
			% [owner, cond_name])
	if source == "dir_charge_ready" \
			and (String(def.get("dir", "")).is_empty()
				or float(def.get("msec", -1.0)) < 0.0):
		errors.append("%s: carga sem dir/msec validos: %s"
			% [owner, cond_name])

static func format_report(result: Dictionary) -> String:
	var lines: Array = []
	lines.append("VALIDADOR DE CONDICOES NOMEADAS COM ESCOPO")
	lines.append("personagens conferidos: %d | condicoes: %d"
		% [int(result.get("characters", 0)),
			int(result.get("conditions", 0))])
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
		lines.append("RESULTADO: condicoes declaradas validas.")
	else:
		lines.append("RESULTADO: condicoes declaradas INVALIDAS, "
			+ "corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func validate_project() -> Dictionary:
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
					"conditions": {}})
				continue
			characters.append({
				"character_id": String(data.character_id),
				"conditions": data.conditions,
				"overrides": data.stance_condition_overrides,
				"usage": data.condition_usage,
				"stance_ids": data.stance_ids(),
			})
	return validate_data(characters)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
