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
# - projétil do oponente vindo de longe: bloqueia com a chance do nível,
#   após um atraso de reação igual ao intervalo de decisão do nível
#   (Fácil demora mais e bloqueia menos; Difícil reage rápido e quase
#   sempre). Sem isso a IA caminhava pra dentro de cada blast/hadouken,
#   porque o block de perto só vale até close_range * 1.4 (308px).

@export var close_range: float = 220.0
@export var far_range: float = 520.0
# Distância em que a IA percebe um projétil vindo e começa a reagir.
@export var projectile_react_range: float = 720.0
@export var block_chance: float = 0.6
@export var special_chance: float = 0.35
@export var decision_interval_frames: int = 18
# Fase F: agressividade (chance de atacar de perto) e personagem da IA.
# Defaults = comportamento atual (nivel Normal); apply_level muda.
@export var aggression: float = 1.0
var character_id: String = "balanced"
var level: int = 1 # 0 Facil, 1 Normal, 2 Dificil

const LEVELS := [
	{"nome": "FACIL", "interval": 42, "block": 0.3, "special": 0.15, "aggression": 0.45},
	{"nome": "NORMAL", "interval": 18, "block": 0.6, "special": 0.35, "aggression": 1.0},
	{"nome": "DIFICIL", "interval": 8, "block": 0.85, "special": 0.55, "aggression": 1.0},
]

# Dificuldade parametrizada (blueprint: reacao 1,0s->0,2s, agressividade
# 0,3->0,9). Normal reproduz exatamente os numeros de antes da Fase F.
func apply_level(novo_level: int) -> String:
	level = clampi(novo_level, 0, LEVELS.size() - 1)
	var cfg: Dictionary = LEVELS[level]
	decision_interval_frames = int(cfg["interval"])
	block_chance = float(cfg["block"])
	special_chance = float(cfg["special"])
	aggression = float(cfg["aggression"])
	return String(cfg["nome"])

var _cooldown: int = 0
var _motion_queue: Array = []
var _held_dir: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()
# Reação a projétil: rola uma vez quando ele entra no alcance e trava
# a decisão até a ameaça sumir (não re-rola a cada frame).
var _proj_threat_seen: bool = false
var _proj_will_block: bool = false
var _proj_react_timer: int = 0
var _proj_blocking: bool = false

func _init() -> void:
	_rng.randomize()

# Seed fixa para o harness de balanceamento IA x IA (reprodutivel).
# No jogo normal ninguem chama: a IA continua aleatoria.
func set_seed(value: int) -> void:
	_rng.seed = value

# Distância do projétil do oponente mais próximo vindo em direção ao
# lutador (INF se nenhum). Projéteis são filhos da raiz da cena, irmãos
# dos lutadores (ver ProjectileSpawnerComponent e _clear_projectiles).
static func incoming_projectile_distance(fighter: Node2D) -> float:
	if not fighter or not fighter.get_parent():
		return INF
	var best := INF
	for child in fighter.get_parent().get_children():
		if child is HadoukenProjectile and child.is_active():
			if child.owner_fighter() == fighter:
				continue
			var dx: float = fighter.global_position.x - child.global_position.x
			# Só ameaça se está na frente e vindo na direção do lutador.
			if dx * child.velocity_x() <= 0.0:
				continue
			if absf(fighter.global_position.y - child.global_position.y) > 320.0:
				continue
			best = minf(best, absf(dx))
	return best

# Decisão pura/testável. Retorna {"direction": Vector2, "action": String}.
# facing = sinal pra onde o lutador da IA olha (1 direita, -1 esquerda).
# projectile_distance = distância do projétil vindo (INF = nenhum).
func decide(distance: float, facing: float, target_attacking: bool,
		projectile_distance: float = INF) -> Dictionary:
	if projectile_distance <= projectile_react_range and _rng.randf() < block_chance:
		return {"direction": Vector2(-facing, 0), "action": ""}
	if target_attacking and distance <= close_range * 1.4 and _rng.randf() < block_chance:
		return {"direction": Vector2(-facing, 0), "action": ""}
	if distance > far_range:
		if _rng.randf() < special_chance:
			if character_id == "zoner":
				_queue_zoner_blast(facing)
				return {"direction": Vector2(-facing, 0), "action": ""}
			_queue_hadouken(facing)
			return {"direction": Vector2(0, 1), "action": ""}
		return {"direction": Vector2(facing, 0), "action": ""}
	if distance > close_range:
		return {"direction": Vector2(facing, 0), "action": ""}
	if _rng.randf() >= aggression:
		return {"direction": Vector2(-facing, 0), "action": ""}
	var action := "punch_light" if _rng.randf() < 0.6 else "kick_light"
	return {"direction": Vector2.ZERO, "action": action}

# Zoner da IA: segura Tras o bastante pra carga (600ms) e solta Frente+soco.
func _queue_zoner_blast(facing: float) -> void:
	_motion_queue.clear()
	for i in 42:
		_motion_queue.append([Vector2(-facing, 0), ""])
	_motion_queue.append([Vector2(facing, 0), "punch_light"])

func _queue_hadouken(facing: float) -> void:
	_motion_queue = [
		[Vector2(0, 1), ""], [Vector2(0, 1), ""],
		[Vector2(facing, 1), ""], [Vector2(facing, 1), ""],
		[Vector2(facing, 0), "punch_light"],
	]

# Chamado 1x por frame de física pelo MatchManager.
# projectile_distance = distância do projétil do oponente vindo em
# direção à IA (INF = nenhum), ver incoming_projectile_distance().
func tick(distance: float, facing: float, target_attacking: bool,
		projectile_distance: float = INF) -> Dictionary:
	var threat := projectile_distance <= projectile_react_range
	if threat and not _proj_threat_seen:
		_proj_threat_seen = true
		_proj_will_block = _rng.randf() < block_chance
		_proj_react_timer = decision_interval_frames
		_proj_blocking = false
	if threat and _proj_will_block:
		if _proj_react_timer > 0:
			# Ainda reagindo: mantém o que estava fazendo.
			_proj_react_timer -= 1
			return {"direction": _held_dir, "action": ""}
		_motion_queue.clear()
		_proj_blocking = true
		_held_dir = Vector2(-facing, 0)
		return {"direction": _held_dir, "action": ""}
	if not threat and _proj_threat_seen:
		_proj_threat_seen = false
		_proj_will_block = false
		if _proj_blocking:
			_proj_blocking = false
			_cooldown = 0 # decide de novo já no próximo frame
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
