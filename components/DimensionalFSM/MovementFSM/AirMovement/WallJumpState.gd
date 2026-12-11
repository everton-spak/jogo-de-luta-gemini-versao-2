class_name WallJumpState
extends State

# Blueprint Fase F (FightingChampion WallJumpState): ricocheteia pra fora
# do canto — impulso pra longe da parede + pra cima, depois cai normal.

@export var wall_jump_speed_x: float = 650.0
@export var wall_jump_force_y: float = 1650.0
@export var wall_jump_gravity: float = 5600.0

var _dir: float = 1.0

func _ready() -> void:
	stance_dim = "air"
	strength_dim = "none"
	type_dim = "wall_jump"
	recovery_state = "FallState"

func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	var query_dict: Dictionary = payload.get("query", {})
	_dir = float(query_dict.get("dir_x", 1.0))
	if _dir == 0.0:
		_dir = 1.0
	if movement and movement.has_method("clear_active_jump"):
		movement.clear_active_jump()
	if fighter:
		# Permite grudar de novo (ex.: parede oposta apos atravessar).
		fighter.wall_cling_used = false
		fighter.velocity = Vector2(wall_jump_speed_x * _dir, -wall_jump_force_y)
		if posture:
			posture.apply("air")
	if anim:
		anim.play("jump_forward")

func physics_update(delta: float) -> void:
	super.physics_update(delta)
	if not fighter:
		return
	if fighter.is_on_floor():
		fighter.velocity = Vector2.ZERO
		transition_requested.emit("IdleState", {})
		return
	fighter.velocity.y += wall_jump_gravity * delta
	fighter.velocity.x = wall_jump_speed_x * _dir
	if fighter.velocity.y >= 0.0:
		transition_requested.emit("FallState", {"query": {
			"dir_x": _dir, "horizontal_speed": 500.0, "gravity": 2900.0}})

func get_tags() -> Array[String]:
	return ["WallJump", "Air", "Movement", "Airborne"]
