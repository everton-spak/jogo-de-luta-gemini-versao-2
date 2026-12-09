class_name NormalThrowState
extends AttackStateBase

# Throw normal (LK+HP). Dados em data/moves/normal_throw.tres (Fase D).
# type_dim "throw" faz o AttackComponent ligar hitbox.is_throw; o
# ThrowHurtBox do defensor resolve grab/tech (tech tambem e LK+HP).

func _ready() -> void:
	stance_dim = "ground"
	type_dim = "throw"
	cancel_tier_dim = 3
	recovery_state = "IdleState"
