class_name CrouchHeavyKick
extends AttackStateBase

func _ready() -> void:
	stance_dim = "crouch"
	type_dim = "kick"
	strength_dim = "heavy"
	cancel_tier_dim = 2 # forte
