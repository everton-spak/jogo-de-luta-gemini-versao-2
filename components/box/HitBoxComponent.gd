class_name HitboxComponent
extends BoxComponent

signal attack_connected(target_box: Component, contact_point: Vector2)

@export_group("Dados do Ataque")
@export var damage: int = 10
@export var knockback_force: Vector2 = Vector2(300, -150)
@export var hitstun_duration: float = 0.3
@export var hitstop_duration: float = 0.1
@export var is_throw: bool = false
## "high" (defende em pé), "low" (defende agachado), "mid" (qualquer defesa)
@export var attack_level: String = "mid"
## Orcamento de combo: quanto este golpe enche o medidor do
## defensor ao acertar em hitstun (0 = neutro). Vem do .tres
## via AttackComponent (corpo-a-corpo) ou do launch (projetil).
@export var combo_budget_cost: int = 0
## Golpe condicional de uso limitado: declaracao do .tres
## via AttackComponent (corpo-a-corpo) ou do launch
## (projetil). Gatilho vazio/usos 0 = desligado.
@export var conditional_trigger: String = ""
@export var conditional_uses_per_match: int = 0
@export var conditional_damage_multiplier: float = 1.0
@export var conditional_launch: bool = false
## Estado folha que originou o golpe (chave dos usos por
## partida e da sequencia de whiffs no Fighter atacante).
var conditional_move_name: String = ""
## Status temporario empilhavel: declaracao do .tres via
## AttackComponent (corpo-a-corpo) ou do launch (projetil).
## Id vazio/duracao 0 = desligado.
@export var status_id: String = ""
@export var status_duration_frames: int = 0
@export var status_clear_on_hit: bool = true

var _hit_targets: Array = []

func _on_initialized() -> void:
	disable_box()

func enable_box() -> void:
	_hit_targets.clear()
	super.enable_box()

# Contato detectado pelo SimPhysics (entered do par hitbox x caixa
# do defensor). Mesmo contrato do antigo callback de area da engine:
# confirma hitstop/cancel do atacante na deteccao; a reacao do
# defensor e enfileirada pela caixa dele no StrikeResolver.
func handle_contact(target_box: Component, contact_point: Vector2) -> void:
	if target_box == null:
		return
	# Nunca acerta o próprio lutador nem acerta o mesmo alvo duas vezes na mesma ativação.
	if target_box.fighter == fighter or target_box in _hit_targets:
		return

	var is_valid_hit = false
	# 1. Verifica se a colisão é válida (Golpe Normal vs Agarrão)
	if not is_throw and target_box is HurtboxComponent:
		is_valid_hit = true
	elif is_throw and target_box is ThrowHurtboxComponent:
		is_valid_hit = true

	if not is_valid_hit:
		return

	# Ignora alvo invencível ou já em KO (não aplica hitstop nem confirma hit).
	if target_box.fighter:
		var target_fsm = target_box.fighter.get_component("StateMachine")
		if target_fsm:
			var target_tags: Array[String] = target_fsm.get_tags()
			if "Invincible" in target_tags or "KO" in target_tags:
				return

	_hit_targets.append(target_box)

	# Throw: hit-confirm/hitstop ficam pra resolucao do lote
	# (StrikeResolver), porque strike simultaneo do defensor cancela
	# o throw e throw cancelado nao pode confirmar. Ver ThrowHurtBox.
	if is_throw:
		return

	# Congela o atacante (quando golpe corpo-a-corpo) e notifica CancelComponent.
	# Strike confirma na deteccao: strike enfileirado sempre resolve
	# (hit ou block), entao o confirm nao depende do lote.
	var is_melee := (get_parent() is Component)
	if fighter and is_melee:
		var my_hitstop = fighter.get_component("HitstopComponent")
		if my_hitstop:
			my_hitstop.start_hitstop(hitstop_duration)
		var my_cancel = fighter.get_component("CancelComponent")
		if my_cancel and my_cancel.has_method("confirm_hit"):
			my_cancel.confirm_hit()

	attack_connected.emit(target_box, contact_point)
