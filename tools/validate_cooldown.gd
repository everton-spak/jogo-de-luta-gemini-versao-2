extends SceneTree

# Validador estatico do cooldown declarativo por golpe e
# grupo (ideia do Granblue Fantasy Versus: Rising, aprovada
# em 2026-12-27).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere cooldown_frames/cooldown_group/
# cooldown_start de cada .tres em data/moves/ (inclui os de
# move_data_overrides, que moram na mesma pasta): faixa
# 0..3600, gatilho em uso/contato/fim_projetil, grupo texto
# sem espacos nas pontas. Aviso: fim_projetil em golpe sem
# projetil (spawn_tick 0) nunca dispara; grupo declarado
# com cooldown 0 em todos os membros nao bloqueia nada
# (pode ser intencional: so recebe o bloqueio dos outros).
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_cooldown.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const MAX_FRAMES := 3600
const STARTS := ["uso", "contato", "fim_projetil"]

# ---------- logica pura (testavel sem filesystem) ----------

# moves: Array de Dictionary {name, frames, group, start,
#   spawn_tick}.
static func validate_data(moves: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var com_cooldown := 0
	var grupos: Dictionary = {}
	for entry in moves:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var frames = entry.get("frames", null)
		if typeof(frames) != TYPE_INT and typeof(frames) != TYPE_FLOAT:
			errors.append("%s: cooldown_frames " % nome
				+ "ausente ou nao numerico")
			continue
		var f := int(frames)
		if float(frames) != float(f) or f < 0 or f > MAX_FRAMES:
			errors.append("%s: cooldown_frames %s " % [nome, str(frames)]
				+ "fora da faixa 0..3600")
			continue
		var start = entry.get("start", null)
		if typeof(start) != TYPE_STRING or not (String(start) in STARTS):
			errors.append("%s: cooldown_start %s " % [nome, str(start)]
				+ "invalido (uso/contato/fim_projetil)")
			continue
		var group = entry.get("group", null)
		if typeof(group) != TYPE_STRING:
			errors.append("%s: cooldown_group " % nome
				+ "ausente ou nao e texto")
			continue
		var g := String(group)
		if g != g.strip_edges() or g.contains(" "):
			errors.append("%s: cooldown_group '%s' " % [nome, g]
				+ "invalido (sem espacos)")
			continue
		if f > 0:
			com_cooldown += 1
			if String(start) == "fim_projetil" \
					and int(entry.get("spawn_tick", 0)) <= 0:
				warnings.append("%s: fim_projetil sem projetil " % nome
					+ "(spawn_tick 0): gatilho nunca dispara")
		if g != "":
			if not grupos.has(g):
				grupos[g] = {"membros": 0, "com_cooldown": 0}
			grupos[g]["membros"] = int(grupos[g]["membros"]) + 1
			if f > 0:
				grupos[g]["com_cooldown"] = \
					int(grupos[g]["com_cooldown"]) + 1
	for g in grupos.keys():
		if int(grupos[g]["membros"]) == 1:
			warnings.append("grupo '%s' com um membro so: " % g
				+ "equivalente a sem grupo")
	notes.append("golpes com cooldown ativo (frames > 0): %d"
		% com_cooldown)
	notes.append("grupos declarados: %d" % grupos.size())
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"com_cooldown": com_cooldown, "grupos": grupos.size()}

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE COOLDOWN DECLARATIVO")
	lines.append("golpes conferidos: %d | com cooldown ativo: %d | grupos: %d"
		% [int(result.get("moves", 0)),
		int(result.get("com_cooldown", 0)),
		int(result.get("grupos", 0))])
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
		lines.append("RESULTADO: cooldown declarado valido.")
	else:
		lines.append("RESULTADO: cooldown declarado INVALIDO, "
			+ "corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func validate_project() -> Dictionary:
	var moves: Array = []
	var dir := DirAccess.open(MOVES_DIR)
	if dir:
		var files: Array = []
		for nome in dir.get_files():
			if nome.ends_with(".tres"):
				files.append(nome)
		files.sort()
		for nome in files:
			var data = load(MOVES_DIR + "/" + nome)
			if data == null:
				moves.append({"name": nome, "frames": null})
				continue
			moves.append({
				"name": nome,
				"frames": data.cooldown_frames,
				"group": data.cooldown_group,
				"start": data.cooldown_start,
				"spawn_tick": data.spawn_tick,
			})
	return validate_data(moves)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
