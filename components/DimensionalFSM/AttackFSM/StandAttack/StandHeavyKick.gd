class_name StandHeavyKick
extends AttackStateBase

func _ready() -> void:
	stance_dim = "ground"
	type_dim = "kick"
	strength_dim = "heavy"
	cancel_tier_dim = 2 # forte
