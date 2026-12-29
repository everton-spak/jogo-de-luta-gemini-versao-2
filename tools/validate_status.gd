extends SceneTree

# Validador estatico do status temporario declarativo
# empilhavel (ideia do Persona 4 Arena Ultimax, ailments,
# aprovada em 2026-12-29).
#
# No padrao dos outros validadores: so le dado, nao muda
# comportamento. Confere status_id/status_duration_frames/
# status_clear_on_hit de cada .tres em data/moves/ e a
# regra/parametros de cada personagem em data/characters/
# (status_max_simultaneous e status_effects):
# id vazio (desligado) ou nomeado
# (veneno/trava_movimento/dreno_medidor), duracao
# 0..3600, clear booleano; maximo simultaneo 1..8;
# parametros de efeito dentro da faixa (tick_interval
# 1..3600, tick_damage 0..100, amount 0..100,
# speed_multiplier 0.1..1.0). Avisos: id declarado com
# duracao 0 nunca aplica; duracao > 0 sem id nunca
# aplica; efeito declarado que nenhum golpe aplica
# (parametro dormente, esperado enquanto desligado).
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_status.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.

const MOVES_DIR := "res://data/moves"
const CHARACTERS_DIR := "res://data/characters"
const MAX_DURATION := 3600
const STATUS_IDS := ["veneno", "trava_movimento",
	"dreno_medidor"]

# ---------- logica pura (testavel sem filesystem) ----------

# moves: Array de Dictionary {name, status_id, duration,
#   clear_on_hit}. characters: Array de Dictionary
#   {character_id, max_simultaneous, effects}.
static func validate_data(moves: Array,
		characters: Array = []) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var ativos := 0
	var ids_aplicados: Dictionary = {}
	for entry in moves:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var nome := String(entry.get("name", "?"))
		var status_id = entry.get("status_id", null)
		if typeof(status_id) != TYPE_STRING \
				or (String(status_id) != "" \
				and not (String(status_id) in STATUS_IDS)):
			errors.append("%s: status_id %s " \
				% [nome, str(status_id)]
				+ "invalido (vazio/veneno/"
				+ "trava_movimento/dreno_medidor)")
			continue
		var duration = entry.get("duration", null)
		if typeof(duration) != TYPE_INT \
				and typeof(duration) != TYPE_FLOAT:
			errors.append("%s: status_duration_frames " % nome
				+ "ausente ou nao numerico")
			continue
		var d := int(duration)
		if float(duration) != float(d) or d < 0 \
				or d > MAX_DURATION:
			errors.append("%s: status_duration_frames %s " \
				% [nome, str(duration)]
				+ "fora da faixa 0..3600")
			continue
		var clear = entry.get("clear_on_hit", null)
		if typeof(clear) != TYPE_BOOL:
			errors.append("%s: status_clear_on_hit " % nome
				+ "ausente ou nao booleano")
			continue
		var sid := String(status_id)
		if sid != "" and d > 0:
			ativos += 1
			ids_aplicados[sid] = true
		else:
			if sid != "" and d == 0:
				warnings.append("%s: status '%s' com " \
					% [nome, sid]
					+ "duracao 0: nunca aplica")
			if sid == "" and d > 0:
				warnings.append("%s: duracao %d sem " \
					% [nome, d]
					+ "status_id: nunca aplica")
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("personagem invalido "
				+ "(nao e um objeto)")
			continue
		var cid := String(entry.get("character_id", "?"))
		var maximo = entry.get("max_simultaneous", null)
		if typeof(maximo) != TYPE_INT \
				and typeof(maximo) != TYPE_FLOAT:
			errors.append("%s: status_max_simultaneous " % cid
				+ "ausente ou nao numerico")
			continue
		var m := int(maximo)
		if float(maximo) != float(m) or m < 1 or m > 8:
			errors.append("%s: status_max_simultaneous %s " \
				% [cid, str(maximo)]
				+ "fora da faixa 1..8")
			continue
		var effects = entry.get("effects", null)
		if typeof(effects) != TYPE_DICTIONARY:
			errors.append("%s: status_effects " % cid
				+ "ausente ou nao e um objeto")
			continue
		for sid in effects.keys():
			if not (String(sid) in STATUS_IDS):
				errors.append("%s: status_effects com id " \
					% cid + "desconhecido: " + String(sid))
				continue
			var params = effects[sid]
			if typeof(params) != TYPE_DICTIONARY:
				errors.append("%s/%s: parametros invalidos" \
					% [cid, String(sid)])
				continue
			_validate_params(cid, String(sid), params,
				errors)
			if not ids_aplicados.has(String(sid)):
				notes.append("%s/%s: efeito declarado, " \
					% [cid, String(sid)]
					+ "nenhum golpe aplica ainda")
	notes.append("golpes com status ativo "
		+ "(id + duracao > 0): %d" % ativos)
	return {"errors": errors, "warnings": warnings,
		"notes": notes, "moves": moves.size(),
		"characters": characters.size(), "ativos": ativos}

static func _validate_params(cid: String, sid: String,
		params: Dictionary, errors: Array) -> void:
	match sid:
		"veneno", "dreno_medidor":
			var interval = params.get(
				"tick_interval_frames", null)
			if typeof(interval) != TYPE_INT \
					and typeof(interval) != TYPE_FLOAT:
				errors.append("%s/%s: tick_interval_frames " \
					% [cid, sid]
					+ "ausente ou nao numerico")
			elif int(interval) < 1 or int(interval) > 3600:
				errors.append("%s/%s: tick_interval_frames " \
					% [cid, sid] + "%s fora da faixa 1..3600"
					% str(interval))
			if sid == "veneno":
				var dano = params.get("tick_damage", null)
				if typeof(dano) != TYPE_INT \
						and typeof(dano) != TYPE_FLOAT:
					errors.append("%s/%s: tick_damage " \
						% [cid, sid]
						+ "ausente ou nao numerico")
				elif float(dano) < 0.0 or float(dano) > 100.0:
					errors.append("%s/%s: tick_damage %s " \
						% [cid, sid, str(dano)]
						+ "fora da faixa 0..100")
			else:
				var amount = params.get("amount", null)
				if typeof(amount) != TYPE_INT \
						and typeof(amount) != TYPE_FLOAT:
					errors.append("%s/%s: amount " \
						% [cid, sid]
						+ "ausente ou nao numerico")
				elif float(amount) < 0.0 \
						or float(amount) > 100.0:
					errors.append("%s/%s: amount %s " \
						% [cid, sid, str(amount)]
						+ "fora da faixa 0..100")
		"trava_movimento":
			var mult = params.get("speed_multiplier", null)
			if typeof(mult) != TYPE_INT \
					and typeof(mult) != TYPE_FLOAT:
				errors.append("%s/%s: speed_multiplier " \
					% [cid, sid]
					+ "ausente ou nao numerico")
			elif float(mult) < 0.1 or float(mult) > 1.0:
				errors.append("%s/%s: speed_multiplier %s " \
					% [cid, sid, str(mult)]
					+ "fora da faixa 0.1..1.0")

static func format_report(result: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("VALIDADOR DE STATUS TEMPORARIO DECLARATIVO")
	lines.append("golpes conferidos: %d | com status ativo: %d"
		% [int(result.get("moves", 0)),
		int(result.get("ativos", 0))])
	lines.append("personagens conferidos: %d"
		% int(result.get("characters", 0)))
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
		lines.append("RESULTADO: status declarado valido.")
	else:
		lines.append("RESULTADO: status declarado INVALIDO, "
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
					"status_id": null})
				continue
			moves.append({
				"name": nome,
				"status_id": data.status_id,
				"duration": data.status_duration_frames,
				"clear_on_hit": data.status_clear_on_hit,
			})
	var characters: Array = []
	var cdir := DirAccess.open(CHARACTERS_DIR)
	if cdir:
		var cfiles: Array = []
		for nome in cdir.get_files():
			if nome.ends_with(".tres"):
				cfiles.append(nome)
		cfiles.sort()
		for nome in cfiles:
			var data = load(CHARACTERS_DIR + "/" + nome)
			if data == null:
				characters.append({"character_id": nome})
				continue
			characters.append({
				"character_id": data.character_id,
				"max_simultaneous":
					data.status_max_simultaneous,
				"effects": data.status_effects,
			})
	return validate_data(moves, characters)

func _init() -> void:
	var result := validate_project()
	print(format_report(result))
	quit(0 if result["errors"].is_empty() else 1)
