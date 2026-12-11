class_name AirDashMove
extends MoveComponent

# Blueprint Fase F: LP+LK no ar = air dash (mesmo composto do dash de
# chao, que continua intacto). Uma vez por pulo; reseta ao pousar
# (Fighter._physics_process). Direcao segurada manda; neutro = pra frente.

func _ready() -> void:
	allowed_tags = ["Airborne"]
	buffer_window_msec = 220

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if not fighter or fighter.is_on_floor():
		return {}
	if fighter.air_dash_used:
		return {}
	var fsm = fighter.get_component("StateMachine")
	if fsm:
		var tags = fsm.get_tags()
		if "AirDash" in tags or "WallCling" in tags or "Hurt" in tags:
			return {}
	if buffer.simultaneous and buffer.simultaneous.is_simultaneous_buffered(["punch_light", "kick_light"]):
		buffer.simultaneous.consume_simultaneous(["punch_light", "kick_light"])
		var facing := 1.0
		var f_comp = fighter.get_component("FacingComponent")
		if f_comp:
			facing = f_comp.current_facing
		var held_x := 0.0
		if buffer.input:
			held_x = signf(buffer.input.get_movement_direction().x)
		var dir_x: float = held_x if held_x != 0.0 else facing
		fighter.air_dash_used = true
		return {
			"type": "air_dash",
			"stance": "air",
			"direction": "any",
			"dir_x": dir_x,
		}
	return {}
