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
# - projétil do oponente vindo de longe: reage com a chance do nível,
#   após um atraso de reação igual ao intervalo de decisão do nível
#   (Fácil demora mais e reage menos; Difícil reage rápido e quase
#   sempre). Sem isso a IA caminhava pra dentro de cada blast/hadouken,
#   porque o block de perto só vale até close_range * 1.4 (308px).
#   Da reação, uma fração (jump_over_chance) pula pra frente por cima
#   do projétil em vez de bloquear — só na janela de distância em que
#   o pulo cruza o projétil no alto; a queima-roupa bloqueia.
# - entre projéteis / oponente longe: fecha distância com dash pra
#   frente (LP+LK) com a chance do nível, em vez de só caminhar e
#   esperar o próximo blast (perdia devagar pra chip/guard). O Zoner
#   da IA não avança de dash: o plano dele é manter distância.

@export var close_range: float = 220.0
@export var far_range: float = 520.0
# Distância em que a IA percebe um projétil vindo e começa a reagir.
@export var projectile_react_range: float = 720.0
@export var block_chance: float = 0.6
# Fração das reações a projétil que viram pulo por cima (o resto é
# block, que continua majoritário em todos os níveis).
@export var jump_over_chance: float = 0.2
# Janela de distância do projétil em que pular cruza por cima no alto:
# longe demais pousa em cima dele, perto demais é suicídio (bloqueia).
@export var jump_trigger_range: float = 440.0
@export var jump_min_range: float = 240.0
# Chance de fechar distância com dash pra frente entre projéteis.
@export var advance_chance: float = 0.55
@export var special_chance: float = 0.35
@export var decision_interval_frames: int = 18
# Fase F: agressividade (chance de atacar de perto) e personagem da IA.
# Defaults = comportamento atual (nivel Normal); apply_level muda.
@export var aggression: float = 1.0
var character_id: String = "balanced"
var level: int = 1 # 0 Facil, 1 Normal, 2 Dificil

const LEVELS := [
	{"nome": "FACIL", "interval": 42, "block": 0.3, "jump": 0.1, "advance": 0.25, "special": 0.15, "aggression": 0.45},
	{"nome": "NORMAL", "interval": 18, "block": 0.6, "jump": 0.2, "advance": 0.55, "special": 0.35, "aggression": 1.0},
	{"nome": "DIFICIL", "interval": 8, "block": 0.85, "jump": 0.3, "advance": 0.85, "special": 0.55, "aggression": 1.0},
]

# Dificuldade parametrizada (blueprint: reacao 1,0s->0,2s, agressividade
# 0,3->0,9). Normal reproduz exatamente os numeros de antes da Fase F.
func apply_level(novo_level: int) -> String:
	level = clampi(novo_level, 0, LEVELS.size() - 1)
	var cfg: Dictionary = LEVELS[level]
	decision_interval_frames = int(cfg["interval"])
	block_chance = float(cfg["block"])
	jump_over_chance = float(cfg["jump"])
	advance_chance = float(cfg["advance"])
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
# Reação escolhida pra este projétil: "block" ou "jump" (travada).
var _proj_mode: String = ""
var _proj_jumped: bool = false
var _proj_jump_timer: int = 0
# Frames até poder tentar outro dash de avanço (dash dura ~16+ frames;
# sem isso a IA apertaria LP+LK no meio do dash e sairia normal).
var _dash_cooldown: int = 0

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

# Dash pra frente = composto LP+LK com direção segurada (decisão do
# Everton). Retorna a decisão com os dois botões no mesmo frame;
# quem injeta (MatchManager/harness) usa "actions" no override.
func _dash_forward(facing: float) -> Dictionary:
	_dash_cooldown = 28
	return {"direction": Vector2(facing, 0), "action": "",
		"actions": ["punch_light", "kick_light"]}

func _wants_advance_dash(self_neutral: bool = true) -> bool:
	# Zoner mantém distância; os outros fecham entre projéteis.
	# Só em neutro no chão: apertar LP+LK em blockstun/hitstun/ataque
	# consome os botões e o gate de cancel barra o dash (perdido).
	return self_neutral and character_id != "zoner" \
		and _dash_cooldown <= 0 and _rng.randf() < advance_chance

# Lutador da IA livre pra agir no chão (idle/walk/run), sem estar
# atacando, em hitstun/blockstun, dashando ou caído.
static func is_neutral_ground(fighter: Node2D) -> bool:
	if not fighter:
		return true
	var fsm = fighter.get("root_fsm")
	if not fsm:
		return true
	var tags: Array = fsm.get_tags()
	for bad in ["Attacking", "Hurt", "Blocking", "Dashing", "Knockdown",
			"Dodge", "Airborne"]:
		if bad in tags:
			return false
	return "Ground" in tags or "Neutral" in tags or "Stand" in tags

# Decisão pura/testável. Retorna {"direction": Vector2, "action": String}
# (e "actions": Array quando são dois botões no mesmo frame, dash).
# facing = sinal pra onde o lutador da IA olha (1 direita, -1 esquerda).
# projectile_distance = distância do projétil vindo (INF = nenhum).
func decide(distance: float, facing: float, target_attacking: bool,
		projectile_distance: float = INF,
		self_neutral: bool = true) -> Dictionary:
	if projectile_distance <= projectile_react_range and _rng.randf() < block_chance:
		if _rng.randf() < jump_over_chance \
				and projectile_distance >= jump_min_range \
				and projectile_distance <= jump_trigger_range:
			return {"direction": Vector2(facing, -1), "action": ""}
		return {"direction": Vector2(-facing, 0), "action": ""}
	if target_attacking and distance <= close_range * 1.4 and _rng.randf() < block_chance:
		return {"direction": Vector2(-facing, 0), "action": ""}
	if distance > far_range:
		# Quem não é zoner fecha distância primeiro: trocar projétil de
		# longe com um zoner é perder devagar (blast é mais rápido).
		if _wants_advance_dash(self_neutral):
			return _dash_forward(facing)
		if _rng.randf() < special_chance:
			if character_id == "zoner":
				_queue_zoner_blast(facing)
				return {"direction": Vector2(-facing, 0), "action": ""}
			_queue_hadouken(facing)
			return {"direction": Vector2(0, 1), "action": ""}
		return {"direction": Vector2(facing, 0), "action": ""}
	if distance > close_range:
		# Média distância sem projétil vindo (ex.: zoner em recovery/
		# charge): dash pra entrar no alcance de pressão em vez de
		# caminhar devagar até o próximo blast.
		if _wants_advance_dash(self_neutral):
			return _dash_forward(facing)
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
		projectile_distance: float = INF,
		self_neutral: bool = true) -> Dictionary:
	_dash_cooldown = maxi(0, _dash_cooldown - 1)
	var threat := projectile_distance <= projectile_react_range
	if threat and not _proj_threat_seen:
		_proj_threat_seen = true
		_proj_will_block = _rng.randf() < block_chance
		# Da reação, uma fração pula por cima; o resto bloqueia.
		_proj_mode = "jump" if _proj_will_block \
			and _rng.randf() < jump_over_chance else "block"
		_proj_react_timer = decision_interval_frames
		_proj_blocking = false
		_proj_jumped = false
		_proj_jump_timer = 0
	if threat and _proj_will_block:
		if _proj_react_timer > 0:
			# Ainda reagindo: mantém o que estava fazendo.
			_proj_react_timer -= 1
			return {"direction": _held_dir, "action": ""}
		_motion_queue.clear()
		if _proj_mode == "jump" and not _proj_jumped:
			if projectile_distance > jump_trigger_range:
				# Cedo pra pular (pousaria em cima): espera segurando
				# pra trás, que também protege se errar o tempo.
				_proj_blocking = true
				_held_dir = Vector2(-facing, 0)
				return {"direction": _held_dir, "action": ""}
			if projectile_distance >= jump_min_range and self_neutral:
				_proj_jumped = true
				_proj_jump_timer = 14
				_proj_blocking = false
				_held_dir = Vector2(facing, -1)
				return {"direction": _held_dir, "action": ""}
			# A queima-roupa não pula: cai pro block.
			_proj_mode = "block"
		if _proj_jumped:
			# No ar por cima do projétil: segura frente-cima um pouco
			# e depois só frente, pra cair perto do oponente.
			_proj_jump_timer = maxi(0, _proj_jump_timer - 1)
			_held_dir = Vector2(facing, -1) if _proj_jump_timer > 0 \
				else Vector2(facing, 0)
			return {"direction": _held_dir, "action": ""}
		_proj_blocking = true
		_held_dir = Vector2(-facing, 0)
		return {"direction": _held_dir, "action": ""}
	if not threat and _proj_threat_seen:
		_proj_threat_seen = false
		_proj_will_block = false
		if _proj_blocking or _proj_jumped:
			_proj_blocking = false
			_proj_jumped = false
			_proj_mode = ""
			_cooldown = 0 # decide de novo já no próximo frame (avança)
	if not _motion_queue.is_empty():
		var step: Array = _motion_queue.pop_front()
		_held_dir = step[0]
		return {"direction": step[0], "action": step[1]}
	_cooldown -= 1
	if _cooldown <= 0:
		_cooldown = decision_interval_frames
		var d := decide(distance, facing, target_attacking, INF, self_neutral)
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
