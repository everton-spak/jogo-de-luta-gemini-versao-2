extends SceneTree
# Validador estatico dos dados de cancel (NSGo/Klotho): destino
# inexistente, janela fora do golpe, cancel impossivel pelo tier,
# loop que o anti-loop nao cobre e listas por resultado inconsistentes.
# Rode: godot --headless --path . --script res://tests/test_validate_cancel.gd
const Validator := preload("res://tools/validate_cancel.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _config() -> Dictionary:
	return {
		"cancel_lists_by_result": {
			"whiff": ["tier", "gatling", "self"],
			"block": ["tier", "gatling", "self", "special"],
			"hit": ["tier", "gatling", "self", "special"],
			"neutral": ["tier", "gatling", "self", "special"],
		},
		"enable_gatling": true,
		"require_hit_to_special_cancel": false,
		"max_special_cancels_per_combo": 0,
		"block_reused_moves_in_sequence": true,
		"allow_cancel_in_startup": true,
		"allow_cancel_in_active": true,
		"allow_cancel_in_recovery": true,
		"gatling": {"light": ["light"], "heavy": []},
	}

func _move(move_name: String, tier: int, strength := "light",
		can_self := false) -> Dictionary:
	return {"name": move_name, "tier": tier, "strength": strength,
		"can_cancel_self": can_self, "startup_frames": 3,
		"active_frames": 4, "recovery_frames": 8}

func _base_moves() -> Array:
	return [_move("Jab", 1, "light", true), _move("Short", 1),
		_move("Fierce", 2, "heavy"), _move("Fireball", 3, "light"),
		_move("Super", 4, "heavy")]

func _has(items: Array, fragment: String) -> bool:
	for item in items:
		if String(item).contains(fragment):
			return true
	return false

func _init() -> void:
	# Dado valido passa (self-cancel do Jab vira aviso de rapid fire).
	var ok := Validator.validate_data(_config(), _base_moves())
	check(ok["errors"].is_empty(), "dado valido passa sem erros (%s)"
		% str(ok["errors"]))
	check(_has(ok["warnings"], "rapid fire"),
		"self-cancel permitido e apontado como loop nao coberto")

	# Destino de cancel inexistente (etapa 2).
	var moves := _base_moves()
	moves[0]["cancel_targets"] = {"hit": ["Fierce", "GolpeFantasma"]}
	var missing := Validator.validate_data(_config(), moves)
	check(_has(missing["errors"], "destino de cancel inexistente"),
		"destino inexistente e erro")

	# Janela de cancel fora da duracao declarada.
	moves = _base_moves()
	moves[0]["cancel_window"] = {"start": 5, "end": 99}
	var window := Validator.validate_data(_config(), moves)
	check(_has(window["errors"], "janela de cancel fora do golpe"),
		"janela fora do golpe e erro")
	moves[0]["cancel_window"] = {"start": 5, "end": 12}
	check(Validator.validate_data(_config(), moves)["errors"].is_empty(),
		"janela dentro do golpe passa")

	# Cancel impossivel pelo tier: heavy -> light sem gatling/self.
	moves = _base_moves()
	moves[2]["cancel_targets"] = {"hit": ["Jab"]}
	var tier := Validator.validate_data(_config(), moves)
	check(_has(tier["errors"], "impossivel pelo"),
		"cancel impossivel pelo tier e apontado")

	# Loop de gatling sem anti-loop nao e coberto; com anti-loop, cobre.
	var config := _config()
	config["block_reused_moves_in_sequence"] = false
	var loop := Validator.validate_data(config, _base_moves())
	check(_has(loop["errors"], "loop de gatling nao coberto"),
		"loop sem anti-loop e erro")
	check(not _has(ok["errors"], "loop"),
		"loop com anti-loop ligado nao e erro")

	# Listas inconsistentes: resultado ausente, categoria desconhecida,
	# special no whiff com hit-confirm exigido.
	config = _config()
	config["cancel_lists_by_result"].erase("block")
	check(_has(Validator.validate_data(config, _base_moves())["errors"],
		"lista de cancel ausente"), "lista por resultado ausente e erro")
	config = _config()
	config["cancel_lists_by_result"]["hit"] = ["tier", "magia"]
	check(_has(Validator.validate_data(config, _base_moves())["errors"],
		"categoria desconhecida"), "categoria desconhecida e erro")
	config = _config()
	config["require_hit_to_special_cancel"] = true
	config["cancel_lists_by_result"]["whiff"].append("special")
	check(_has(Validator.validate_data(config, _base_moves())["errors"],
		"inconsistente"), "special no whiff com hit-confirm e inconsistente")

	# Janela de fase fechada nas tres fases.
	config = _config()
	config["allow_cancel_in_startup"] = false
	config["allow_cancel_in_active"] = false
	config["allow_cancel_in_recovery"] = false
	check(_has(Validator.validate_data(config, _base_moves())["errors"],
		"janela de cancel fechada"), "tres fases fechadas e erro")

	# Override de personagem apontando estado/arquivo inexistente.
	var override := Validator.validate_data(_config(), _base_moves(),
		[{"character": "novo", "state": "NaoExiste",
			"path": "res://data/moves/nada.tres", "exists": false}])
	check(_has(override["errors"], "estado inexistente")
		and _has(override["errors"], "arquivo inexistente"),
		"override quebrado e apontado")

	# Projeto real: sem erros, avisos so os reais (rapid fire dos LP).
	var real := Validator.validate_project()
	check(real["errors"].is_empty(),
		"projeto real sem erros de cancel (%s)" % str(real["errors"]))
	check(real["moves"].size() >= 30,
		"projeto real confere os golpes folha (%d)" % real["moves"].size())
	check(_has(real["warnings"], "StandLightPunch"),
		"projeto real aponta rapid fire do LP em pe")
	check(Validator.format_report(real).contains("dados de cancel validos"),
		"relatorio real diz que os dados sao validos")

	print("TESTE VALIDADOR DE CANCEL: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
