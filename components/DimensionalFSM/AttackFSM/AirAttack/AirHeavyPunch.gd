class_name AirHeavyPunch
extends AttackStateBase

func _ready() -> void:
	stance_dim = "air"
	type_dim = "punch"
	strength_dim = "heavy"
	cancel_tier_dim = 2 # forte
