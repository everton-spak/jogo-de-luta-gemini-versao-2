extends SceneTree

# Validador estatico do golpe condicional declarativo de uso
# limitado (ideia do Mortal Kombat 11, Krushing Blow,
# aprovada em 2026-12-28).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere conditional_trigger/
# conditional_uses_per_match/conditional_damage_multiplier/
# conditional_launch de cada .tres em data/moves/ (inclui os
# de move_data_overrides, que moram na mesma pasta):
# gatilho vazio (desligado) ou nomeado
# (counter/punish/whiffs_seguidos), usos por partida 0..10,
# multiplicador de dano 1.0..3.0. Avisos: gatilho declarado
# com usos 0 nunca dispara; usos > 0 sem gatilho nunca
# dispara; launch ou multiplicador > 1.0 sem disparo
# possivel e efeito morto; disparo possivel com efeito
# neutro (mult 1.0 e sem launch) consome uso sem mudar nada.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_conditional.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const MAX_USES := 10
const TRIGGERS := ["counter", "punish", "whiffs_seguidos"]

# ---------- logica pura (testavel sem filesystem) ----------

# moves: Array de Dictionary {name, trigger, uses,
#   multiplier, launch}.
static func validate_data(moves: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var ativos := 0
	for entry in moves:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var trigger = entry.get("trigger", null)
		if typeof(trigger) != TYPE_STRING \
				or (String(trigger) != "" \
				and not (String(trigger) in TRIGGERS)):
			errors.append("%s: conditional_trigger %s " \
				% [nome, str(trigger)]
				+ "invalido (vazio/counter/punish/"
				+ "whiffs_seguidos)")
			continue
		var uses = entry.get("uses", null)
		if typeof(uses) != TYPE_INT and typeof(uses) != TYPE_FLOAT:
			errors.append("%s: conditional_uses_per_match " % nome
				+ "ausente ou nao numerico")
			continue
		var u := int(uses)
		if float(uses) != float(u) or u < 0 or u > MAX_USES:
			errors.append("%s: conditional_uses_per_match %s " \
				% [nome, str(uses)]
				+ "fora da faixa 0..10")
			continue
		var mult = entry.get("multiplier", null)
		if typeof(mult) != TYPE_INT and typeof(mult) != TYPE_FLOAT:
			errors.append("%s: conditional_damage_multiplier " \
				% nome + "ausente ou nao numerico")
			continue
		var m := float(mult)
		if m < 1.0 or m > 3.0:
			errors.append("%s: conditional_damage_multiplier %s " \
				% [nome, str(mult)]
				+ "fora da faixa 1.0..3.0")
			continue
		var launch = entry.get("launch", null)
		if typeof(launch) != TYPE_BOOL:
			errors.append("%s: conditional_launch " % nome
				+ "ausente ou nao booleano")
			continue
		var t := String(trigger)
		var pode_disparar := t != "" and u > 0
		if pode_disparar:
			ativos += 1
			if m == 1.0 and not bool(launch):
				warnings.append("%s: dispara mas o efeito e " % nome
					+ "neutro (mult 1.0, sem launch): consome "
					+ "uso sem mudar nada")
		else:
			if t != "" and u == 0:
				warnings.append("%s: gatilho '%s' com usos 0: " \
					% [nome, t] + "nunca dispara")
			if t == "" and u > 0:
				warnings.append("%s: usos %d sem gatilho: " \
					% [nome, u] + "nunca dispara")
			if bool(launch) or m > 1.0:
				warnings.append("%s: efeito declarado sem " % nome
					+ "disparo possivel (launch/mult mortos)")
	notes.append("golpes com condicional ativo "
		+ "(gatilho + usos > 0): %d" % ativos)
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"ativos": ativos}

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE GOLPE CONDICIONAL DECLARATIVO")
	lines.append("golpes conferidos: %d | com condicional ativo: %d"
		% [int(result.get("moves", 0)),
		int(result.get("ativos", 0))])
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
		lines.append("RESULTADO: condicional declarado valido.")
	else:
		lines.append("RESULTADO: condicional declarado INVALIDO, "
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
				moves.append({"name": nome, "trigger": null})
				continue
			moves.append({
				"name": nome,
				"trigger": data.conditional_trigger,
				"uses": data.conditional_uses_per_match,
				"multiplier": data.conditional_damage_multiplier,
				"launch": data.conditional_launch,
			})
	return validate_data(moves)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
