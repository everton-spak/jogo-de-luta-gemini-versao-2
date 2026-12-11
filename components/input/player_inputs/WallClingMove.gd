class_name WallClingMove
extends MoveComponent

# Blueprint Fase F: no ar, encostado na parede e segurando em direcao a
# ela (sem estar subindo forte), gruda brevemente. Uma vez por tempo no
# ar. Nao dispara durante air dash/wall jump nem em hitstun.

func _ready() -> void:
	allowed_tags = ["Airborne"]
	buffer_window_msec = 220

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if not fighter or fighter.is_on_floor():
		return {}
	if fighter.wall_cling_used:
		return {}
	var side: float = fighter.wall_side()
	if side == 0.0:
		return {}
	# So gruda caindo ou perto do apice, nao no meio da subida do pulo.
	if fighter.velocity.y < -250.0:
		return {}
	var fsm = fighter.get_component("StateMachine")
	if fsm:
		var tags = fsm.get_tags()
		if "AirDash" in tags or "WallCling" in tags or "WallJump" in tags or "Hurt" in tags:
			return {}
	if not buffer.input:
		return {}
	var dir: Vector2 = buffer.input.get_movement_direction()
	if signf(dir.x) != side or dir.x == 0.0:
		return {}
	# Cima+longe e wall jump, nao cling (WallJumpMove vem antes na lista).
	return {
		"type": "wall_cling",
		"stance": "air",
		"direction": "any",
		"wall_side": side,
	}
