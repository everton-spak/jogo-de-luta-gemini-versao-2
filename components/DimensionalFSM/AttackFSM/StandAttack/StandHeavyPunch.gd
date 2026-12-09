class_name StandHeavyPunch
extends AttackStateBase

func _ready() -> void:
	stance_dim = "ground"
	type_dim = "punch"
	strength_dim = "heavy"
	cancel_tier_dim = 2 # forte
