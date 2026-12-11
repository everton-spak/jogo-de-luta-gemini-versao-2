class_name WallJumpMove
extends MoveComponent

# Blueprint Fase F: encostado na parede do cenario no ar, Cima + direcao
# contraria a parede = wall jump (fuga do canto). Grudado (WallCling),
# so Cima tambem vale, como no FightingChampion (tecla W).

func _ready() -> void:
	allowed_tags = ["Airborne"]
	buffer_window_msec = 220

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if not fighter or fighter.is_on_floor():
		return {}
	var side: float = fighter.wall_side()
	if side == 0.0:
		return {}
	if not buffer.input:
		return {}
	var dir: Vector2 = buffer.input.get_movement_direction()
	if dir.y >= -0.5:
		return {}
	var fsm = fighter.get_component("StateMachine")
	var clinging: bool = fsm != null and "WallCling" in fsm.get_tags()
	if signf(dir.x) != -side and not clinging:
		return {}
	return {
		"type": "wall_jump",
		"stance": "air",
		"direction": "any",
		"dir_x": -side,
		"wall_side": side,
	}
