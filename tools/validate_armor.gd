extends SceneTree

# Validador estatico da janela de armadura declarativa
# por golpe (ideia do Tekken 8, Power Crush, aprovada em
# 2026-12-30).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere armor_start_frame/
# armor_end_frame/armor_max_hits/
# armor_damage_multiplier/armor_vs/
# armor_absorb_delay_frames de cada .tres em
# data/moves/: frames 0..3600 com inicio <= fim quando
# ligada, max_hits 0..100, multiplicador 0.0..2.0,
# atraso 0..600, armor_vs vazio (padrao high,mid) ou
# lista de high/mid/low sem repeticao. Avisos: janela
# declarada com max_hits 0 nunca absorve; max_hits > 0
# com janela 0..0 so absorve no frame 0; multiplicador
# ou atraso declarados com armadura desligada sao
# dormentes.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_armor.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const MAX_FRAME := 3600
const MAX_HITS := 100
const MAX_DELAY := 600
const LEVELS := ["high", "mid", "low"]

# ---------- logica pura (testavel sem filesystem) ----------

# moves: Array de Dictionary {name, start, end,
#   max_hits, multiplier, vs, delay}.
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
		var start = entry.get("start", null)
		var end = entry.get("end", null)
		var max_hits = entry.get("max_hits", null)
		var delay = entry.get("delay", null)
		var valido := true
		for par in [["armor_start_frame", start],
				["armor_end_frame", end],
				["armor_max_hits", max_hits],
				["armor_absorb_delay_frames", delay]]:
			var valor = par[1]
			if typeof(valor) != TYPE_INT \
					and typeof(valor) != TYPE_FLOAT:
				errors.append("%s: %s ausente ou nao numerico"
					% [nome, par[0]])
				valido = false
			elif float(valor) != float(int(valor)):
				errors.append("%s: %s %s nao e inteiro"
					% [nome, par[0], str(valor)])
				valido = false
		if not valido:
			continue
		var s := int(start)
		var e := int(end)
		var hits := int(max_hits)
		var d := int(delay)
		if s < 0 or s > MAX_FRAME:
			errors.append("%s: armor_start_frame %d fora da faixa 0..3600"
				% [nome, s])
			continue
		if e < 0 or e > MAX_FRAME:
			errors.append("%s: armor_end_frame %d fora da faixa 0..3600"
				% [nome, e])
			continue
		if hits < 0 or hits > MAX_HITS:
			errors.append("%s: armor_max_hits %d fora da faixa 0..100"
				% [nome, hits])
			continue
		if d < 0 or d > MAX_DELAY:
			errors.append("%s: armor_absorb_delay_frames %d fora da faixa 0..600"
				% [nome, d])
			continue
		if hits > 0 and e < s:
			errors.append("%s: janela de armadura invertida (%d > %d)"
				% [nome, s, e])
			continue
		var multiplier = entry.get("multiplier", null)
		if typeof(multiplier) != TYPE_INT \
				and typeof(multiplier) != TYPE_FLOAT:
			errors.append("%s: armor_damage_multiplier ausente ou nao numerico"
				% nome)
			continue
		if float(multiplier) < 0.0 \
				or float(multiplier) > 2.0:
			errors.append("%s: armor_damage_multiplier %s fora da faixa 0.0..2.0"
				% [nome, str(multiplier)])
			continue
		var vs = entry.get("vs", null)
		if typeof(vs) != TYPE_STRING:
			errors.append("%s: armor_vs ausente ou nao e texto"
				% nome)
			continue
		var vistos: Array = []
		var vs_valido := true
		for token in String(vs).split(",", false):
			var t := token.strip_edges().to_lower()
			if not (t in LEVELS):
				errors.append("%s: armor_vs com tipo desconhecido: %s"
					% [nome, t])
				vs_valido = false
			elif t in vistos:
				errors.append("%s: armor_vs com tipo repetido: %s"
					% [nome, t])
				vs_valido = false
			else:
				vistos.append(t)
		if not vs_valido:
			continue
		if hits > 0:
			ativos += 1
			if s == 0 and e == 0:
				warnings.append("%s: armadura ligada so no frame 0 (janela 0..0)"
					% nome)
		else:
			if s != 0 or e != 0:
				warnings.append("%s: janela %d..%d com armor_max_hits 0: nunca absorve"
					% [nome, s, e])
			if float(multiplier) != 1.0 or d != 0 \
					or String(vs) != "":
				notes.append("%s: multiplicador/atraso/vs declarados com armadura desligada (dormente)"
					% nome)
	notes.append("golpes com armadura ativa (max_hits > 0): %d"
		% ativos)
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"ativos": ativos}

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE JANELA DE ARMADURA DECLARATIVA")
	lines.append("golpes conferidos: %d | com armadura ativa: %d"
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
		lines.append("RESULTADO: armadura declarada valida.")
	else:
		lines.append("RESULTADO: armadura declarada INVALIDA, corrija os erros.")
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
				moves.append({"name": nome})
				continue
			moves.append({
				"name": nome,
				"start": data.armor_start_frame,
				"end": data.armor_end_frame,
				"max_hits": data.armor_max_hits,
				"multiplier":
					data.armor_damage_multiplier,
				"vs": data.armor_vs,
				"delay": data.armor_absorb_delay_frames,
			})
	return validate_data(moves)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
