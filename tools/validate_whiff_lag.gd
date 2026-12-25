extends SceneTree

# Validador estatico do whiff-lag declarativo por golpe
# (ideia do Rivals of Aether, aprovada em 2026-12-25).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere whiff_recovery_multiplier de cada
# .tres em data/moves/ (inclui os de move_data_overrides,
# que moram na mesma pasta): faixa valida 1.0..2.0.
# Aviso: multiplicador > 1.0 em golpe sem recovery (base e
# close zeradas) nao tem efeito — recovery 0 nao alonga.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_whiff_lag.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const MIN_MULT := 1.0
const MAX_MULT := 2.0

# ---------- logica pura (testavel sem filesystem) ----------

# moves: Array de Dictionary {name, multiplier, recovery,
#   recovery_close}.
static func validate_data(moves: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var com_whiff_lag := 0
	for entry in moves:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var mult = entry.get("multiplier", null)
		if typeof(mult) != TYPE_FLOAT and typeof(mult) != TYPE_INT:
			errors.append("%s: whiff_recovery_multiplier "
				% nome + "ausente ou nao numerico")
			continue
		var m := float(mult)
		if is_nan(m) or m < MIN_MULT or m > MAX_MULT:
			errors.append("%s: whiff_recovery_multiplier %.3f "
				% [nome, m] + "fora da faixa 1.0..2.0")
			continue
		if m > 1.0:
			com_whiff_lag += 1
			var recovery := int(entry.get("recovery", 0))
			var recovery_close := int(
				entry.get("recovery_close", 0))
			if recovery <= 0 and recovery_close <= 0:
				warnings.append("%s: multiplicador %.2f sem "
					% [nome, m] + "recovery (base e close 0): "
					+ "whiff-lag sem efeito")
	notes.append("golpes com whiff-lag ativo (mult > 1.0): %d"
		% com_whiff_lag)
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"com_whiff_lag": com_whiff_lag}

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE WHIFF-LAG DECLARATIVO")
	lines.append("golpes conferidos: %d | com whiff-lag ativo: %d"
		% [int(result.get("moves", 0)),
			int(result.get("com_whiff_lag", 0))])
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
		lines.append("RESULTADO: whiff-lag declarado valido.")
	else:
		lines.append("RESULTADO: whiff-lag declarado INVALIDO, "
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
				moves.append({"name": nome,
					"multiplier": null})
				continue
			moves.append({
				"name": nome,
				"multiplier": data.whiff_recovery_multiplier,
				"recovery": data.recovery_frames,
				"recovery_close": data.recovery_frames_close,
			})
	return validate_data(moves)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
