class_name HadoukenProjectile
extends Node2D

# Projetil em ponto fixo (determinismo etapa 4): posicao/velocidade
# autoritativas em sim_pos/sim_vel (Vector2i, 1024 subpixels por
# pixel), integracao manual no tick de fisica e deteccao pelo
# SimPhysics com o circulo autorado abaixo (centro/raio que a cena
# tinha na shape da engine). O no e so exibicao.

const SimPhysicsScript := preload("res://components/game/SimPhysics.gd")

@export var base_speed: float = 500.0

# Circulo de contato autorado: centro em relacao a origem (antes
# do espelho pela direcao e da escala do spawn) e raio, em pixels.
const HIT_CENTER := Vector2(35.1, 1.3)
const HIT_RADIUS := 61.224

var sim_id: int = 0
var sim_pos: Vector2i = Vector2i.ZERO
var sim_vel: Vector2i = Vector2i.ZERO
var _sim_ready: bool = false
var _resto_x: int = 0
var _resto_y: int = 0

var _direction: float = 1.0
var _speed: float = 500.0
var _speed_y: float = 0.0
var _active: bool = false
var _dead: bool = false
# Estado que disparou o projétil (ex.: StandHadoukenLight); vai no
# hit-confirm pra identificar o golpe (Combo Trials do treino).
var source_move_name: String = ""

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hitbox: HitboxComponent = $HitboxComponent

func _ready() -> void:
	if sim_id == 0:
		sim_id = SimPhysicsScript.next_projectile_id()
	sync_sim_from_node()
	if _hitbox:
		_hitbox.initialize_once() if _hitbox.has_method("initialize_once") else _hitbox._on_initialized()

# Leituras pra IA decidir bloquear projétil de longe (AiInput.gd).
func is_active() -> bool:
	return _active and not _dead

func owner_fighter() -> Node:
	return _hitbox.fighter if _hitbox else null

func hitbox_component() -> HitboxComponent:
	return _hitbox

func velocity_x() -> float:
	if not _active:
		return 0.0
	# sim_vel e a velocidade autoritativa; _direction/_speed sao o
	# registro do launch (fallback pra projetil montado a mao).
	return SimPhysicsScript.to_float(sim_vel.x) if sim_vel.x != 0 \
		else _direction * _speed

func sync_sim_from_node() -> void:
	if not _sim_ready:
		sim_pos = SimPhysicsScript.vec_to_fixed(global_position)
		_sim_ready = true
		return
	var node_fixed := SimPhysicsScript.vec_to_fixed(global_position)
	if node_fixed != sim_pos:
		sim_pos = node_fixed
		_resto_x = 0
		_resto_y = 0

func sync_node_from_sim() -> void:
	if _sim_ready:
		global_position = SimPhysicsScript.vec_to_float(sim_pos)

func hit_center_fixed() -> Vector2i:
	sync_sim_from_node()
	var escala := absf(scale.x)
	return sim_pos + SimPhysicsScript.vec_to_fixed(
		Vector2(HIT_CENTER.x * _direction * escala, HIT_CENTER.y * escala))

func hit_radius_fixed() -> int:
	return SimPhysicsScript.to_fixed(HIT_RADIUS * absf(scale.x))

func launch(dir: float, speed: float, attacker: Node, dmg: int, hitstun: float, knockback: Vector2, speed_y: float = 0.0, combo_budget_cost: int = 0, conditional: Dictionary = {}, status: Dictionary = {}) -> void:
	sync_sim_from_node()
	_direction = dir
	_speed = speed
	_speed_y = speed_y
	_active = true
	sim_vel = Vector2i(SimPhysicsScript.to_fixed(dir * speed),
		SimPhysicsScript.to_fixed(speed_y))
	_resto_x = 0
	_resto_y = 0

	if _hitbox:
		_hitbox.fighter = attacker
		_hitbox.damage = dmg
		_hitbox.hitstun_duration = hitstun
		_hitbox.knockback_force = Vector2(absf(knockback.x), knockback.y)
		_hitbox.attack_level = "mid"
		_hitbox.combo_budget_cost = combo_budget_cost
		_hitbox.conditional_trigger = String(
			conditional.get("trigger", ""))
		_hitbox.conditional_uses_per_match = int(
			conditional.get("uses", 0))
		_hitbox.conditional_damage_multiplier = float(
			conditional.get("multiplier", 1.0))
		_hitbox.conditional_launch = bool(
			conditional.get("launch", false))
		_hitbox.conditional_move_name = source_move_name
		_hitbox.status_id = String(status.get("id", ""))
		_hitbox.status_duration_frames = int(
			status.get("duration", 0))
		_hitbox.status_clear_on_hit = bool(
			status.get("clear_on_hit", true))
		_hitbox.enable_box()

	_anim.flip_h = dir < 0.0
	_anim.rotation = atan2(speed_y, _speed * dir)
	_anim.play("fireball")

# Tick de fisica (determinismo etapa 1) com integracao fixa
# (etapa 4): deslocamento velocidade/60 com resto acumulado.
func _physics_process(delta: float) -> void:
	if _dead or not _active: return
	sync_sim_from_node()
	var passos := int(round(delta * float(SimPhysicsScript.TICK_HZ)))
	for i in maxi(passos, 0):
		var passo_x: Array = SimPhysicsScript.integrate_axis(sim_vel.x, _resto_x)
		sim_pos.x += int(passo_x[0])
		_resto_x = int(passo_x[1])
		var passo_y: Array = SimPhysicsScript.integrate_axis(sim_vel.y, _resto_y)
		sim_pos.y += int(passo_y[0])
		_resto_y = int(passo_y[1])
	sync_node_from_sim()
	# Destroi se sair dos limites horizontais da arena ou tocar o chão (Hadouken aéreo)
	if sim_pos.x < SimPhysicsScript.to_fixed(-300.0) \
			or sim_pos.x > SimPhysicsScript.to_fixed(2220.0) \
			or sim_pos.y >= SimPhysicsScript.to_fixed(1045.0):
		_notify_cooldown_end()
		queue_free()

# Contato com a hurtbox de um lutador, detectado pelo SimPhysics
# (a reacao ja foi enfileirada pela hurtbox): consome o projetil
# com hit-confirm, exceto alvo invencivel/KO, como no callback
# antigo. Clash entre projeteis e tratado no SimPhysics.
func _on_contact_fighter(target: Node) -> void:
	if _dead: return
	if _hitbox and target == _hitbox.fighter:
		return
	if _target_is_hittable(target):
		_on_hit(true)

func _target_is_hittable(target: Node) -> bool:
	if not target or not target.has_method("get_component"):
		return true
	var fsm = target.get_component("StateMachine")
	if fsm:
		var tags: Array[String] = fsm.get_tags()
		if "Invincible" in tags or "KO" in tags:
			return false
	return true

# Projetil sumiu: avisa o dono pro cooldown fim_projetil
# armar (e contato pendente limpar se saiu sem conectar).
func _notify_cooldown_end() -> void:
	if _hitbox and _hitbox.fighter \
			and _hitbox.fighter.has_method(
				"notify_cooldown_projectile_end"):
		_hitbox.fighter.notify_cooldown_projectile_end(
			source_move_name)

func _on_hit(confirm_attacker_hit: bool = false) -> void:
	if _dead: return
	_dead = true
	_notify_cooldown_end()
	# Hit confirm de projetil: avisa o CancelComponent do dono quando o
	# projetil conecta num lutador (clash entre projeteis nao confirma).
	if confirm_attacker_hit and _hitbox and _hitbox.fighter and _hitbox.fighter.has_method("get_component"):
		var cancel = _hitbox.fighter.get_component("CancelComponent")
		if cancel and cancel.has_method("confirm_hit"):
			cancel.confirm_hit(source_move_name)
	_active = false
	if _hitbox:
		_hitbox.disable_box()
	_anim.play("fireball_impact")
	if not _anim.animation_finished.is_connected(queue_free):
		_anim.animation_finished.connect(queue_free)
