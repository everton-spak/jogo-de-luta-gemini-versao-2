class_name MeterChargeMove
extends MoveComponent

# Carga manual do super meter segurando um golpe (decisao do Everton:
# "charge so vai acontecer segurando algum golpe").
# Regra: segurar QUALQUER botao de golpe (LP/HP/LK/HK) por HOLD_MSEC
# continuos, no chao e sem estar atacando, entra no MeterChargeState.
# O aperto inicial ainda dispara o golpe normal/especial normalmente;
# o charge so comeca se o jogador continuar segurando depois dele.
# Durante especial com charge_pause_frame o jogador esta "Attacking",
# entao este trigger nao interfere no charge dos especiais.
# Soltar todos os botoes encerra (ver MeterChargeState).

const HOLD_MSEC: float = 400.0
const BUTTONS: Array[String] = ["punch_light", "punch_heavy", "kick_light", "kick_heavy"]

func _ready() -> void:
	if allowed_tags.is_empty():
		allowed_tags = ["Grounded"]

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if not buffer.fighter or not buffer.charge:
		return {}
	var fsm = buffer.fighter.get_component("StateMachine")
	if fsm:
		var tags = fsm.get_tags()
		if "MeterCharging" in tags or "Attacking" in tags or "Dashing" in tags or "Dodge" in tags:
			return {}
	for btn in BUTTONS:
		if buffer.charge.get_button_charge_time(btn) >= HOLD_MSEC:
			return {"type": "meter_charge", "stance": "ground", "direction": "any"}
	return {}
