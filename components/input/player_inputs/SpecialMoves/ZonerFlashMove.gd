class_name ZonerFlashMove
extends MoveComponent

# Fase F (Zoner): anti-aereo de charge direcional — segurar Baixo (ou
# Baixo-Tras) por charge_msec, depois Cima + chute. Reusa o estado
# "shoryuken" da FSM; numeros dos .tres zoner_flash_* via CharacterData.
# So dispara pro personagem "zoner" (required_character na cena).
# O InputBuffer avalia este move ANTES do JumpMove, senao Cima+chute
# viraria pulo + chute aereo e o flash nunca sairia.

@export var charge_msec: float = 600.0

func _ready() -> void:
	allowed_tags = ["Cancellable"]
	buffer_window_msec = 350

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if fighter and not fighter.check_condition("no_chao"):
		return {}
	if not fighter or not fighter.check_condition("carga_pronta",
			{"dir": "D", "msec": charge_msec}):
		return {}
	var dir_string := buffer.interpreter.get_direction_string() if buffer.interpreter else "N"
	if not ("U" in dir_string):
		return {}
	var btn = _resolve_strength_button(buffer, "kick", buffer_window_msec)
	if btn.is_empty():
		return {}
	if not _button_aged(buffer, btn.button):
		return {}
	# Cooldown: recusa nao gasta a carga direcional.
	if fighter and not fighter.cooldown_allows_query(
			{"type": "shoryuken", "strength": btn.strength,
			"stance": "ground"}):
		return {}
	buffer.history.consume_action(btn.button)
	buffer.charge.consume_dir_charge("D")
	return {"type": "shoryuken", "strength": btn.strength, "stance": "ground"}
