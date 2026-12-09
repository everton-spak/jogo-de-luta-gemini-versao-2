class_name MeterChargeMove
extends MoveComponent

# Carga manual do super meter: HK+HP simultaneos (kick_heavy+punch_heavy),
# mantidos segurados. Entra no MeterChargeState, que incrementa a MeterBar
# enquanto os dois botoes estiverem pressionados. Solta um dos dois -> sai.

func _ready() -> void:
	if allowed_tags.is_empty():
		allowed_tags = ["Grounded"]

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if buffer.fighter:
		var fsm = buffer.fighter.get_component("StateMachine")
		if fsm and "MeterCharging" in fsm.get_tags():
			return {}
	if not buffer.simultaneous or not buffer.simultaneous.is_simultaneous_buffered(["kick_heavy", "punch_heavy"]):
		return {}
	buffer.simultaneous.consume_simultaneous(["kick_heavy", "punch_heavy"])
	return {"type": "meter_charge", "stance": "ground", "direction": "any"}
