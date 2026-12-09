class_name AirHadoukenHeavy
extends ProjectileAttackState

func _ready() -> void:
	stance_dim = "air"
	type_dim = "hadouken"
	strength_dim = "heavy"
	cancel_tier_dim = 3
	spawn_marker_alt = "ProjectileSpawnAir"
