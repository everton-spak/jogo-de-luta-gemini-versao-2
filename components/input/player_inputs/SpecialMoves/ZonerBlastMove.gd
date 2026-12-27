class_name ZonerBlastMove
extends MoveComponent

# Fase F (Zoner): projetil de charge direcional — segurar Tras (ou Baixo-Tras)
# por charge_msec, depois Frente + soco. Reusa o estado "hadouken" da FSM;
# os numeros vem dos .tres zoner_blast_* via CharacterData.move_data_overrides.
# So dispara pro personagem "zoner" (required_character na cena).
# Fica DEPOIS do MeterChargeMove na MoveList: HK+HP continua sendo charge
# de medidor, nunca vira blast.

@export var charge_msec: float = 600.0

func _ready() -> void:
	allowed_tags = ["Cancellable"]
	buffer_window_msec = 350

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if fighter and not fighter.check_condition("no_chao"):
		return {}
	if not fighter or not fighter.check_condition("carga_pronta",
			{"dir": "B", "msec": charge_msec}):
		return {}
	var dir_string := buffer.interpreter.get_direction_string() if buffer.interpreter else "N"
	if not ("F" in dir_string):
		return {}
	var btn = _resolve_strength_button(buffer, "punch", buffer_window_msec)
	if btn.is_empty():
		return {}
	if not _button_aged(buffer, btn.button):
		return {}
	# Cooldown: recusa nao gasta a carga direcional.
	if fighter and not fighter.cooldown_allows_query(
			{"type": "hadouken", "strength": btn.strength,
			"stance": "ground"}):
		return {}
	buffer.history.consume_action(btn.button)
	buffer.charge.consume_dir_charge("B")
	return {"type": "hadouken", "strength": btn.strength, "stance": "ground"}
