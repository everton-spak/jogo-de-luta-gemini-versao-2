class_name BoxComponent
extends Component

# Caixa de combate como dado (determinismo etapa 4): offset/tamanho
# autorados em pixels (float, como nos .tres/cena) e estado
# ligado/desligado; a geometria de mundo e AABB em ponto fixo
# calculada do sim_pos do lutador. Nao ha mais area/shape da engine
# decidindo contato: quem detecta e o SimPhysics, no fim do tick,
# com entered/exited por diff de pares sobrepostos.

const SimPhysicsScript := preload("res://components/game/SimPhysics.gd")

@export_group("Geometria")
## Centro da caixa em relacao a origem do lutador (pixels).
@export var box_offset: Vector2 = Vector2.ZERO
## Tamanho da caixa (pixels).
@export var box_size: Vector2 = Vector2(10, 10)
## Espelha o offset x com o facing (proximity: autorada pra direita).
## Hitbox nao usa: o offset ja entra assinado pelo AttackComponent.
@export var flip_with_facing: bool = false

var _box_active: bool = true

func enable_box() -> void:
	_box_active = true

func disable_box() -> void:
	_box_active = false

func is_active() -> bool:
	return _box_active

func world_center_fixed() -> Vector2i:
	if fighter == null:
		return SimPhysicsScript.vec_to_fixed(box_offset)
	fighter.sync_sim_from_node()
	var offset := box_offset
	if flip_with_facing:
		var facing = get_component("FacingComponent")
		if facing:
			offset.x *= facing.current_facing
	return fighter.sim_pos + SimPhysicsScript.vec_to_fixed(offset)

func world_center() -> Vector2:
	return SimPhysicsScript.vec_to_float(world_center_fixed())

# AABB de mundo em coordenadas dobradas (ver SimPhysics.aabb).
func world_aabb() -> Array:
	return SimPhysicsScript.aabb(world_center_fixed(),
		SimPhysicsScript.vec_to_fixed(box_size))

# Retangulo de mundo em pixels (autoria visual/debug).
func world_rect() -> Rect2:
	var centro := world_center()
	return Rect2(centro - box_size * 0.5, box_size)

# ==========================================
# INVINCIBILIDADE (i-frames)
# Invuln = box desligado por N segundos e re-ligado automaticamente.
# Reusa o enable_box/disable_box; quem chama é qualquer state (DashState, DodgeState,
# ShoryukenLight/Heavy, KnockdownState futuro, super freeze). Cada caller pode passar
# uma `source` pra debug ("dash"/"wakeup"/"super"/"parry").
#
# Pra "invuln total" (strike+throw) chame em AMBOS os boxes (HurtBox e ThrowHurtBox).
# Estados que ativam invuln devem TAMBÉM retornar "Invincible" em get_tags() pra
# consumidores externos (AI, cancel rules) saberem.
#
# Idempotência: chamar com janela menor durante uma maior NÃO encurta — o max vence.
# Cancelamento: cancel_invuln() restaura o estado do box que existia ANTES do invuln
# (não re-liga box que já estava off por outra razão).
# ==========================================

var _invuln_time_remaining: float = 0.0
var _invuln_source: String = ""
var _box_was_active_before_invuln: bool = true

func start_invuln(duration_sec: float, source: String = "") -> void:
	if duration_sec <= 0.0:
		return
	if _invuln_time_remaining > 0.0:
		# Já em invuln — extende só se a nova janela for maior.
		_invuln_time_remaining = max(_invuln_time_remaining, duration_sec)
	else:
		_invuln_time_remaining = duration_sec
		_box_was_active_before_invuln = is_active()
		disable_box()
	_invuln_source = source

func cancel_invuln() -> void:
	if _invuln_time_remaining <= 0.0:
		return
	_invuln_time_remaining = 0.0
	_invuln_source = ""
	if _box_was_active_before_invuln:
		enable_box()

func is_invuln() -> bool:
	return _invuln_time_remaining > 0.0

func get_invuln_source() -> String:
	return _invuln_source

func _physics_process(delta: float) -> void:
	if _invuln_time_remaining <= 0.0:
		return
	_invuln_time_remaining -= delta
	if _invuln_time_remaining <= 0.0:
		_invuln_time_remaining = 0.0
		_invuln_source = ""
		if _box_was_active_before_invuln:
			enable_box()
