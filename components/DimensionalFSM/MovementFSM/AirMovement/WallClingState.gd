class_name WallClingState
extends State

# Blueprint Fase F (FightingChampion WallClingState): ao encostar na parede
# do cenario no ar segurando em direcao a ela, gruda brevemente deslizando
# devagar. Dai: Cima+longe (ou so Cima) = wall jump; segurar pra longe sem
# cima = solta e cai. Uma vez por tempo no ar (Fighter.wall_cling_used).

@export var cling_frames: int = 24 # ~0.4s
@export var slide_speed: float = 140.0

var _wall_side: float = 1.0
var _frames: int = 0

func _ready() -> void:
	stance_dim = "air"
	strength_dim = "none"
	type_dim = "wall_cling"
	recovery_state = "FallState"

func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	var query_dict: Dictionary = payload.get("query", {})
	_wall_side = float(query_dict.get("wall_side", 1.0))
	_frames = 0
	if movement and movement.has_method("clear_active_jump"):
		movement.clear_active_jump()
	if fighter:
		fighter.wall_cling_used = true
		fighter.velocity = Vector2(0.0, slide_speed)
		if posture:
			posture.apply("air")
	if anim:
		anim.play("fall")

func physics_update(_delta: float) -> void:
	super.physics_update(_delta)
	if not fighter:
		return
	if fighter.is_on_floor():
		fighter.velocity = Vector2.ZERO
		transition_requested.emit("IdleState", {})
		return
	# Soltou a parede: direcao pra longe sem cima cai (com cima o
	# WallJumpMove intercepta antes, no buffer).
	if input:
		var dir: Vector2 = input.get_movement_direction()
		if dir.y > -0.5 and signf(dir.x) == -_wall_side and dir.x != 0.0:
			transition_requested.emit("FallState", {"query": {
				"dir_x": -_wall_side, "horizontal_speed": 300.0, "gravity": 2900.0}})
			return
	_frames += 1
	fighter.velocity = Vector2(0.0, slide_speed)
	if _frames >= cling_frames:
		transition_requested.emit("FallState", {"query": {
			"dir_x": 0.0, "horizontal_speed": 0.0, "gravity": 2900.0}})

func get_tags() -> Array[String]:
	return ["WallCling", "Air", "Movement", "Airborne"]
