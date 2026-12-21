class_name ProximityBoxComponent
extends BoxComponent

# Caixa de proximidade (close/far): o SimPhysics detecta a
# sobreposicao com a hurtbox do oponente no fim do tick e chama
# set_target_near; is_target_near e lido no inicio do golpe
# (AttackComponent/ChargeCancel), como era com a area da engine.

signal target_entered(target_fighter: Fighter)
signal target_exited(target_fighter: Fighter)

var is_target_near: bool = false
var current_target: Fighter = null

func _on_initialized() -> void:
	enable_box()

func set_target_near(target: Fighter) -> void:
	if target == current_target:
		is_target_near = target != null
		return
	var antigo := current_target
	current_target = target
	is_target_near = target != null
	if antigo:
		target_exited.emit(antigo)
	if target:
		target_entered.emit(target)
