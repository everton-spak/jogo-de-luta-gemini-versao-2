class_name CrouchTatsumakiLight
extends AttackStateBase

@export var travel_speed: float = 300.0

func _ready() -> void:
	stance_dim = "crouch"
	type_dim = "tatsumaki"
	strength_dim = "light"
	cancel_tier_dim = 3
	recovery_state = "IdleState"

func _apply_enter_velocity() -> void:
	var f_dir = facing.current_facing if facing else 1.0
	fighter.velocity = Vector2(travel_speed * f_dir, 0.0)

func _during_active(_delta: float) -> void:
	if not fighter: return
	if fighter.is_on_wall():
		fighter.velocity.x = 0.0
	else:
		var f_dir = facing.current_facing if facing else 1.0
		fighter.velocity.x = travel_speed * f_dir
