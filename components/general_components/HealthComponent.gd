class_name HealthComponent
extends Component

signal health_changed(new_health: int, max_health: int)
signal died

@export var max_health: int = 1000
var current_health: int

func _on_initialized() -> void:
	current_health = max_health

# Troca a vida maxima (vida por personagem, pacote 4) preservando a
# fracao atual: cheio continua cheio, metade continua metade, zero
# continua zero. HUD e time over leem max_health, entao o percentual
# fica coerente sem ajuste extra.
func set_max_health(novo_max: int) -> void:
	var fracao := 1.0
	if max_health > 0:
		fracao = float(current_health) / float(max_health)
	max_health = maxi(1, novo_max)
	current_health = clampi(int(round(fracao * float(max_health))), 0, max_health)
	health_changed.emit(current_health, max_health)

func take_damage(amount: int) -> void:
	current_health -= amount
	current_health = clampi(current_health, 0, max_health)
	
	health_changed.emit(current_health, max_health)
	
	if current_health <= 0:
		died.emit()

func heal(amount: int) -> void:
	current_health += amount
	current_health = clampi(current_health, 0, max_health)
	health_changed.emit(current_health, max_health)
