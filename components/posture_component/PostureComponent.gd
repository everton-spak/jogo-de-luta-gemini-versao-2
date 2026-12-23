class_name PostureComponent
extends Component

# Geometria da postura do fighter (stand/crouch/air): tamanho+posição
# do corpo (AABB fixa do Fighter) e das caixas hurt/throw, e offset
# do sprite. Etapa 4: sem shapes da engine — apply() escreve a
# geometria em ponto fixo no Fighter e box_offset/box_size nas
# caixas, que o SimPhysics le na integracao/deteccao.
#
# Consumidores:
#   - AttackStateBase._ensure_posture() — sincroniza postura no início do golpe.
#   - CrouchHeavyPunch — temporariamente sobe pra "stand" no startup, lê/escreve
#     sprite_y por frame pra prender os pés no chão.

const SimPhysicsScript := preload("res://components/game/SimPhysics.gd")

@export_group("Stand")
@export var stand_size: Vector2 = Vector2(60, 120)
@export var stand_pos: Vector2 = Vector2(0, -60)

@export_group("Crouch")
@export var crouch_size: Vector2 = Vector2(60, 70)
@export var crouch_pos: Vector2 = Vector2(0, -35)

@export_group("Air")
@export var air_size: Vector2 = Vector2(60, 100)
@export var air_pos: Vector2 = Vector2(0, -50)

# Hurtbox por postura (fase 5 das caixas, 2026-12-22): geometria
# propria, desacoplada do corpo/pushbox acima — mudar a hurtbox nao
# pode mudar chao, parede nem empurrao entre lutadores. Valores na
# cena (player.tscn) alinhados a referencia visual convertida, com
# fundo limitado ao chao (y=130 na origem) e centro x=0 simetrico.
@export_group("Hurtbox")
@export var hurt_stand_size: Vector2 = Vector2(60, 120)
@export var hurt_stand_pos: Vector2 = Vector2(0, -60)
@export var hurt_crouch_size: Vector2 = Vector2(60, 70)
@export var hurt_crouch_pos: Vector2 = Vector2(0, -35)
@export var hurt_air_size: Vector2 = Vector2(60, 100)
@export var hurt_air_pos: Vector2 = Vector2(0, -50)

@export_group("Sprite")
# Ajuste fino do Y do sprite aplicado SEMPRE ao trocar de postura (não muda o offset base).
@export var sprite_y_adjustment: float = 0.0

# Postura atual e geometria aplicada (lidas por teste/autoria).
var current_posture: String = "stand"
var current_size: Vector2 = Vector2.ZERO
var current_pos: Vector2 = Vector2.ZERO
var current_hurt_size: Vector2 = Vector2.ZERO
var current_hurt_pos: Vector2 = Vector2.ZERO

# Geometria da cena capturada na inicializacao: personagem sem
# hurtbox propria no CharacterData volta pra estes valores.
var _scene_hurt := {}

# Alinhamento visual do sprite por personagem (CharacterData):
# offset Y de display por postura + extra por "postura:animacao".
# Cosmetico: nao entra em caixa, fisica nem hash de gameplay.
var _sprite_y_by_posture := {"stand": 0.0, "crouch": 0.0, "air": 0.0}
var _sprite_anim_y_offsets: Dictionary = {}

var sprite: AnimatedSprite2D
# Diferença sprite-corpo capturada no início; aplicada como offset constante.
var _sprite_offset: Vector2 = Vector2.ZERO
var _sprite_offset_captured: bool = false

func _on_initialized() -> void:
	if not fighter:
		return
	sprite = fighter.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite:
		_sprite_offset = sprite.position - stand_pos
		_sprite_offset_captured = true
	_scene_hurt = {
		"stand_size": hurt_stand_size, "stand_pos": hurt_stand_pos,
		"crouch_size": hurt_crouch_size, "crouch_pos": hurt_crouch_pos,
		"air_size": hurt_air_size, "air_pos": hurt_air_pos,
	}
	apply("stand")

# Troca a postura: ajusta corpo, hurtboxes e reposiciona o sprite
# pra manter o offset. Aceita "stand", "crouch", "air" — qualquer
# outro valor cai em "stand".
func apply(posture: String) -> void:
	if not fighter:
		return
	var target_size: Vector2
	var target_pos: Vector2
	var hurt_size: Vector2
	var hurt_pos: Vector2
	match posture:
		"crouch":
			target_size = crouch_size
			target_pos = crouch_pos
			hurt_size = hurt_crouch_size
			hurt_pos = hurt_crouch_pos
		"air":
			target_size = air_size
			target_pos = air_pos
			hurt_size = hurt_air_size
			hurt_pos = hurt_air_pos
		_:
			posture = "stand"
			target_size = stand_size
			target_pos = stand_pos
			hurt_size = hurt_stand_size
			hurt_pos = hurt_stand_pos
	current_posture = posture
	current_size = target_size
	current_pos = target_pos
	current_hurt_size = hurt_size
	current_hurt_pos = hurt_pos

	fighter.body_size_fixed = SimPhysicsScript.vec_to_fixed(target_size)
	fighter.body_offset_fixed = SimPhysicsScript.vec_to_fixed(target_pos)
	var hurt = get_component("HurtboxComponent")
	if hurt:
		hurt.box_offset = hurt_pos
		hurt.box_size = hurt_size
	var throw_box = get_component("ThrowHurtboxComponent")
	if throw_box:
		throw_box.box_offset = target_pos
		throw_box.box_size = Vector2(
			maxf(target_size.x - 10.0, 20.0),
			maxf(target_size.y - 15.0, 20.0))

	if sprite and _sprite_offset_captured:
		sprite.position = target_pos + _sprite_offset \
			+ Vector2(0, sprite_y_adjustment)
	refresh_sprite_offset()

# Aplica os offsets visuais do personagem e reaplica na postura
# atual. Personagem sem declaracao volta pra zero (sem ajuste).
func apply_character_sprite(data) -> void:
	if data != null:
		_sprite_y_by_posture = {
			"stand": data.sprite_y_stand,
			"crouch": data.sprite_y_crouch,
			"air": data.sprite_y_air,
		}
		_sprite_anim_y_offsets = data.sprite_anim_y_offsets.duplicate()
	else:
		_sprite_y_by_posture = {"stand": 0.0, "crouch": 0.0, "air": 0.0}
		_sprite_anim_y_offsets = {}
	refresh_sprite_offset()

# Recalcula o offset Y de display: base da postura + extra da
# animacao atual nesta postura. Chamado ao trocar de postura e ao
# tocar animacao (AnimatedSpriteComponent.play/play_reverse).
func refresh_sprite_offset() -> void:
	if not sprite:
		return
	var extra := 0.0
	var anim := String(sprite.animation)
	var key := current_posture + ":" + anim
	if _sprite_anim_y_offsets.has(key):
		extra = float(_sprite_anim_y_offsets[key])
	# Valores declarados em pixels do jogo; AnimatedSprite2D.offset e
	# em coordenadas locais da textura e e multiplicado pela escala
	# do sprite ao renderizar, entao divide pela escala pra o pe
	# renderizado andar exatamente o declarado (erro de 2026-12-23:
	# -18 virava -54 na tela e o personagem flutuava no idle).
	var escala_y := sprite.scale.y if sprite.scale.y != 0.0 else 1.0
	sprite.offset.y = (float(_sprite_y_by_posture.get(current_posture, 0.0)) + extra) / escala_y

func get_sprite_y() -> float:
	return sprite.position.y if sprite else 0.0

func set_sprite_y(y: float) -> void:
	if sprite:
		sprite.position.y = y

# Hurtbox do personagem (fase 5 das caixas do Ryu): aplica a
# geometria do CharacterData ou restaura a da cena quando o
# personagem nao declara hurtbox propria (ZERO). Corpo/pushbox,
# chao, parede e throw box nao mudam.
func apply_character_hurt(data) -> void:
	if data != null and data.hurt_stand_size != Vector2.ZERO:
		hurt_stand_size = data.hurt_stand_size
		hurt_stand_pos = data.hurt_stand_pos
		hurt_crouch_size = data.hurt_crouch_size
		hurt_crouch_pos = data.hurt_crouch_pos
		hurt_air_size = data.hurt_air_size
		hurt_air_pos = data.hurt_air_pos
	elif not _scene_hurt.is_empty():
		hurt_stand_size = _scene_hurt["stand_size"]
		hurt_stand_pos = _scene_hurt["stand_pos"]
		hurt_crouch_size = _scene_hurt["crouch_size"]
		hurt_crouch_pos = _scene_hurt["crouch_pos"]
		hurt_air_size = _scene_hurt["air_size"]
		hurt_air_pos = _scene_hurt["air_pos"]
	apply(current_posture)
