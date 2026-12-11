class_name AirDashState
extends State

# Blueprint Fase F (FightingChampion AirDashState): dash aereo horizontal
# com gravidade cancelada por poucos frames. Uma vez por pulo (controle no
# Fighter.air_dash_used, resetado ao pousar). Comando: LP+LK no ar.

@export var air_dash_speed: float = 900.0
@export var air_dash_frames: int = 14

var _dir: float = 1.0
var _frames: int = 0

func _ready() -> void:
	stance_dim = "air"
	strength_dim = "none"
	type_dim = "air_dash"
	recovery_state = "FallState"

func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	var query_dict: Dictionary = payload.get("query", {})
	_dir = float(query_dict.get("dir_x", 1.0))
	if _dir == 0.0:
		_dir = 1.0
	_frames = 0
	if movement and movement.has_method("clear_active_jump"):
		movement.clear_active_jump()
	if fighter:
		fighter.velocity = Vector2(air_dash_speed * _dir, 0.0)
		if posture:
			posture.apply("air")
	if anim:
		var facing_dir := 1.0
		if facing:
			facing_dir = facing.current_facing
		anim.play("dash_forward" if _dir == facing_dir else "dash_backward")

func physics_update(_delta: float) -> void:
	super.physics_update(_delta)
	if not fighter:
		return
	if fighter.is_on_floor():
		fighter.velocity = Vector2.ZERO
		transition_requested.emit("IdleState", {})
		return
	_frames += 1
	fighter.velocity = Vector2(air_dash_speed * _dir, 0.0)
	if _frames >= air_dash_frames or fighter.is_on_wall():
		transition_requested.emit("FallState", {"query": {
			"dir_x": _dir, "horizontal_speed": 500.0, "gravity": 2900.0}})

func get_tags() -> Array[String]:
	return ["AirDash", "Dashing", "Air", "Movement", "Airborne"]
