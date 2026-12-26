extends SceneTree

# Validador estatico do orcamento de combo no defensor
# (versao do autor, sem botao de burst, aprovada em
# 2026-12-26 a partir do Undizzy/Drama do Skullgirls).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere combo_budget_cost de cada .tres em
# data/moves/ (inteiro >= 0) e os parametros do sistema no
# CharacterData de cada personagem em data/characters/:
# teto > 0, frames de neutro e decaimento nao negativos,
# fator de dano 0..1 e fator de pushback 1..3.
# Aviso: decaimento 0 com teto finito = medidor nunca esvazia.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_combo_budget.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const CHARACTERS_DIR := "res://data/characters"
const MAX_COST := 10000
const MAX_CAP := 10000
const MAX_NEUTRAL_FRAMES := 3600
const MAX_DECAY := 1000
const MAX_PUSHBACK_FACTOR := 3.0

# ---------- logica pura (testavel sem filesystem) ----------

static func _is_number(v) -> bool:
	return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT

# moves: Array de Dictionary {name, cost}.
# characters: Array de Dictionary {name, cap, neutral_frames,
#   decay_per_frame, damage_factor, pushback_factor}.
static func validate_data(moves: Array,
		characters: Array) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var com_custo := 0
	for entry in moves:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var cost = entry.get("cost", null)
		if not _is_number(cost):
			errors.append("%s: combo_budget_cost " % nome
				+ "ausente ou nao numerico")
			continue
		if float(cost) != floor(float(cost)):
			errors.append("%s: combo_budget_cost %s " % [nome, str(cost)]
				+ "nao e inteiro (medidor conta em frames/pontos inteiros)")
			continue
		var c := int(cost)
		if c < 0 or c > MAX_COST:
			errors.append("%s: combo_budget_cost %d " % [nome, c]
				+ "fora da faixa 0..%d" % MAX_COST)
			continue
		if c > 0:
			com_custo += 1
	var com_fator := 0
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("personagem invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var cap = entry.get("cap", null)
		if not _is_number(cap) or int(cap) <= 0 \
				or int(cap) > MAX_CAP:
			errors.append("%s: combo_budget_cap %s " % [nome, str(cap)]
				+ "fora da faixa 1..%d" % MAX_CAP)
		var neutral = entry.get("neutral_frames", null)
		if not _is_number(neutral) or int(neutral) < 0 \
				or int(neutral) > MAX_NEUTRAL_FRAMES:
			errors.append("%s: combo_budget_neutral_frames %s "
				% [nome, str(neutral)]
				+ "fora da faixa 0..%d" % MAX_NEUTRAL_FRAMES)
		var decay = entry.get("decay_per_frame", null)
		if not _is_number(decay) or int(decay) < 0 \
				or int(decay) > MAX_DECAY:
			errors.append("%s: combo_budget_decay_per_frame %s "
				% [nome, str(decay)]
				+ "fora da faixa 0..%d" % MAX_DECAY)
		elif int(decay) == 0:
			warnings.append("%s: decaimento 0, " % nome
				+ "medidor do orcamento nunca esvazia")
		var dano = entry.get("damage_factor", null)
		if not _is_number(dano) or is_nan(float(dano)) \
				or float(dano) < 0.0 or float(dano) > 1.0:
			errors.append("%s: combo_budget_damage_factor %s "
				% [nome, str(dano)] + "fora da faixa 0..1")
		var push = entry.get("pushback_factor", null)
		if not _is_number(push) or is_nan(float(push)) \
				or float(push) < 1.0 \
				or float(push) > MAX_PUSHBACK_FACTOR:
			errors.append("%s: combo_budget_pushback_factor %s "
				% [nome, str(push)]
				+ "fora da faixa 1..%.1f" % MAX_PUSHBACK_FACTOR)
		if _is_number(dano) and _is_number(push) \
				and (float(dano) != 1.0 or float(push) != 1.0):
			com_fator += 1
	notes.append("golpes com custo ativo (cost > 0): %d" % com_custo)
	notes.append("personagens com fator nao neutro: %d" % com_fator)
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"characters": characters.size(),
		"com_custo": com_custo, "com_fator": com_fator}

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE ORCAMENTO DE COMBO NO DEFENSOR")
	lines.append("golpes conferidos: %d | com custo ativo: %d"
		% [int(result.get("moves", 0)),
			int(result.get("com_custo", 0))])
	lines.append("personagens conferidos: %d | com fator nao neutro: %d"
		% [int(result.get("characters", 0)),
			int(result.get("com_fator", 0))])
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
		lines.append("RESULTADO: orcamento de combo declarado valido.")
	else:
		lines.append("RESULTADO: orcamento de combo declarado INVALIDO, "
			+ "corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func _tres_files(dir_path: String) -> Array:
	var files: Array = []
	var dir := DirAccess.open(dir_path)
	if dir:
		for nome in dir.get_files():
			if nome.ends_with(".tres"):
				files.append(nome)
	files.sort()
	return files

static func validate_project() -> Dictionary:
	var moves: Array = []
	for nome in _tres_files(MOVES_DIR):
		var data = load(MOVES_DIR + "/" + nome)
		if data == null:
			moves.append({"name": nome, "cost": null})
			continue
		moves.append({"name": nome,
			"cost": data.combo_budget_cost})
	var characters: Array = []
	for nome in _tres_files(CHARACTERS_DIR):
		var data = load(CHARACTERS_DIR + "/" + nome)
		if data == null:
			characters.append({"name": nome})
			continue
		characters.append({
			"name": nome,
			"cap": data.combo_budget_cap,
			"neutral_frames": data.combo_budget_neutral_frames,
			"decay_per_frame": data.combo_budget_decay_per_frame,
			"damage_factor": data.combo_budget_damage_factor,
			"pushback_factor": data.combo_budget_pushback_factor,
		})
	return validate_data(moves, characters)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
