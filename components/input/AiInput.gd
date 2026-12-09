class_name AIInputComponent
extends Component

# Fase E: IA simples por distância. Decide direção + botão virtual e o
# MatchManager injeta no InputComponent do oponente via override (F4 liga/
# desliga). Também expõe a mesma interface do InputComponent pra uso direto.
#
# Comportamento:
# - longe: aproxima; às vezes solta especial (sequência 236 + punch_light
#   injetada frame a frame pra o InputBuffer reconhecer o motion)
# - perto: pune com punch_light/kick_light em cooldown
# - oponente atacando perto: segura pra trás (block) com chance

@export var close_range: float = 220.0
@export var far_range: float = 520.0
@export var block_chance: float = 0.6
@export var special_chance: float = 0.35
@export var decision_interval_frames: int = 18

var _cooldown: int = 0
var _motion_queue: Array = []
var _held_dir: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

# Decisão pura/testável. Retorna {"direction": Vector2, "action": String}.
# facing = sinal pra onde o lutador da IA olha (1 direita, -1 esquerda).
func decide(distance: float, facing: float, target_attacking: bool) -> Dictionary:
	if target_attacking and distance <= close_range * 1.4 and _rng.randf() < block_chance:
		return {"direction": Vector2(-facing, 0), "action": ""}
	if distance > far_range:
		if _rng.randf() < special_chance:
			_queue_hadouken(facing)
			return {"direction": Vector2(0, 1), "action": ""}
		return {"direction": Vector2(facing, 0), "action": ""}
	if distance > close_range:
		return {"direction": Vector2(facing, 0), "action": ""}
	var action := "punch_light" if _rng.randf() < 0.6 else "kick_light"
	return {"direction": Vector2.ZERO, "action": action}

func _queue_hadouken(facing: float) -> void:
	_motion_queue = [
		[Vector2(0, 1), ""], [Vector2(0, 1), ""],
		[Vector2(facing, 1), ""], [Vector2(facing, 1), ""],
		[Vector2(facing, 0), "punch_light"],
	]

# Chamado 1x por frame de física pelo MatchManager.
func tick(distance: float, facing: float, target_attacking: bool) -> Dictionary:
	if not _motion_queue.is_empty():
		var step: Array = _motion_queue.pop_front()
		_held_dir = step[0]
		return {"direction": step[0], "action": step[1]}
	_cooldown -= 1
	if _cooldown <= 0:
		_cooldown = decision_interval_frames
		var d := decide(distance, facing, target_attacking)
		_held_dir = d["direction"]
		return d
	return {"direction": _held_dir, "action": ""}

func get_movement_direction() -> Vector2:
	return _held_dir

func is_action_just_pressed(_action_name: String) -> bool:
	return false

func is_action_pressed(_action_name: String) -> bool:
	return false

func is_action_just_released(_action_name: String) -> bool:
	return false
