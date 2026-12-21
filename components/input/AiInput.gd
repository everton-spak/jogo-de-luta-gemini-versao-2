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
# - pressão de perto (contexto de luta via context_for): o alcance
#   real dos normais é ~140px, mas close_range é 220 — a IA antiga
#   atacava no vazio entre 140-220px, parada, só com golpe leve
#   sorteado a cada decisão, sem heavy/throw/cancel. Agora ela entra
#   no alcance (poke baixo agachado chega a ~180px), confirma combo
#   quando o golpe conecta (leve -> forte -> especial), tenta throw
#   (LK+HP) contra quem bloqueia muito, pune recovery de blast/flash
#   ao alcance e não solta hadouken a queima-roupa. Chances por nível:
#   Fácil pressiona pouco, Difícil converte quase sempre.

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
# Pressão de perto: chance de confirmar combo/punir recovery quando a
# janela aparece; throw_chance é a fração das decisões de perto contra
# bloqueador que viram throw em vez de golpe.
@export var pressure_chance: float = 0.55
@export var throw_chance: float = 0.3
# Fracao das reacoes a projetil que viram dodge pra frente (LP+HK,
# i-frames) atravessando o blast, em vez de block/pulo.
@export var dodge_chance: float = 0.15
# Alcance real de pressão: normais em pé conectam até ~140px (hitbox
# 78+32 + hurtbox 30); poke baixo agachado até ~180px. Atacar além
# disso é whiff parado — melhor continuar entrando.
@export var pressure_range: float = 150.0
@export var poke_range: float = 190.0
@export var throw_range: float = 135.0
@export var punish_range: float = 340.0
@export var decision_interval_frames: int = 18
# Fase F: agressividade (chance de atacar de perto) e personagem da IA.
# Defaults = comportamento atual (nivel Normal); apply_level muda.
@export var aggression: float = 1.0
var character_id: String = "balanced"
var level: int = 1 # 0 Facil, 1 Normal, 2 Dificil
# Personalidade de CPU do personagem controlado (CharacterData/.tres,
# ideia do 3D Fighter aprovada em 2026-12-17): estilo, nao
# competencia. apply_personality copia dos dados; os defaults sao
# neutros pra IA sem personagem aplicado. O nivel (apply_level)
# continua mandando em reacao e chances base: Facil segue fraco
# mesmo com personalidade agressiva.
var ai_preferred_distance: float = 260.0
var ai_aggression: float = 0.6
var ai_throw_tendency: float = 0.5
var ai_punish_tendency: float = 0.6
var ai_retreat_tendency: float = 0.4

func apply_personality(data: CharacterData) -> void:
	if data == null:
		return
	character_id = data.character_id
	ai_preferred_distance = data.ai_preferred_distance
	ai_aggression = clampf(data.ai_aggression, 0.0, 1.0)
	ai_throw_tendency = clampf(data.ai_throw_tendency, 0.0, 1.0)
	ai_punish_tendency = clampf(data.ai_punish_tendency, 0.0, 1.0)
	ai_retreat_tendency = clampf(data.ai_retreat_tendency, 0.0, 1.0)

const LEVELS := [
	{"nome": "FACIL", "interval": 42, "block": 0.3, "jump": 0.1, "advance": 0.25, "special": 0.15, "aggression": 0.45, "pressure": 0.2, "throw": 0.1, "dodge": 0.05},
	{"nome": "NORMAL", "interval": 18, "block": 0.6, "jump": 0.2, "advance": 0.55, "special": 0.35, "aggression": 1.0, "pressure": 0.55, "throw": 0.3, "dodge": 0.15},
	{"nome": "DIFICIL", "interval": 8, "block": 0.85, "jump": 0.3, "advance": 0.85, "special": 0.55, "aggression": 1.0, "pressure": 0.9, "throw": 0.65, "dodge": 0.45},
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
	pressure_chance = float(cfg["pressure"])
	throw_chance = float(cfg["throw"])
	dodge_chance = float(cfg["dodge"])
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
var _proj_dodged: bool = false
var _proj_air_attacked: bool = false
var _last_proj_distance: float = INF
var _proj_jump_timer: int = 0
# Frames até poder tentar outro dash de avanço (dash dura ~16+ frames;
# sem isso a IA apertaria LP+LK no meio do dash e sairia normal).
var _dash_cooldown: int = 0
# Pressão: episódio de combo/punish já decidido (rola uma vez por
# janela, não a cada frame) e atraso de reação por nível.
var _combo_episode_done: bool = false
var _combo_react_timer: int = -1
var _punish_episode_done: bool = false
var _punish_react_timer: int = -1
var _throw_cooldown: int = 0
var _target_block_frames: int = 0
# Apos dash de avanco, segura frente pra emendar no Run (680px/s) ate
# entrar no alcance de pressao; sem isso a proxima decisao mudava a
# direcao, o dash terminava em Idle e a aproximacao morria no caminho.
var _advance_hold_frames: int = 0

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
	if ai_preferred_distance < far_range:
		_advance_hold_frames = 55
	return {"direction": Vector2(facing, 0), "action": "",
		"actions": ["punch_light", "kick_light"]}

func _wants_advance_dash(self_neutral: bool = true,
		distance: float = INF) -> bool:
	# Quem prefere distancia longa mantem espaco; os outros fecham
	# entre projeteis, mais quanto maior a agressividade da
	# personalidade. Ja dentro da distancia preferida, nao dasha.
	# Só em neutro no chão: apertar LP+LK em blockstun/hitstun/ataque
	# consome os botões e o gate de cancel barra o dash (perdido).
	return self_neutral and ai_preferred_distance < far_range \
		and distance > ai_preferred_distance \
		and _dash_cooldown <= 0 \
		and _rng.randf() < advance_chance * (0.4 + 0.6 * ai_aggression)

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

# Contexto de luta lido dos dois lutadores (tags da FSM, leaf ativo,
# fase do golpe, hit-confirm). Quem injeta a IA (MatchManager/harness)
# passa isso pro tick; sem contexto a IA decide só por distância, como
# antes. Somente leitura: não altera estado nenhum.
static func context_for(fighter: Node2D, target: Node2D) -> Dictionary:
	var ctx := {}
	if fighter:
		var fsm = fighter.get("root_fsm")
		var tags: Array = fsm.get_tags() if fsm else []
		var leaf = fsm.get_active_leaf() if fsm and fsm.has_method("get_active_leaf") else null
		ctx["self_attacking"] = "Attacking" in tags
		ctx["self_airborne"] = "Airborne" in tags
		ctx["self_state"] = String(leaf.name) if leaf else ""
		ctx["self_tier"] = int(leaf.get("cancel_tier_dim")) if leaf else 0
		var cancel = fighter.get_component("CancelComponent") \
			if fighter.has_method("get_component") else null
		ctx["self_hit_confirmed"] = cancel != null \
			and cancel.has_method("is_hit_confirmed") \
			and cancel.is_hit_confirmed()
		ctx["self_cornered"] = fighter.has_method("wall_side") \
			and float(fighter.wall_side()) != 0.0
	if target:
		var tfsm = target.get("root_fsm")
		var ttags: Array = tfsm.get_tags() if tfsm else []
		var tleaf = tfsm.get_active_leaf() if tfsm and tfsm.has_method("get_active_leaf") else null
		var tattack = target.get_component("AttackComponent") \
			if target.has_method("get_component") else null
		var phase := String(tattack.current_phase()) \
			if tattack and tattack.has_method("current_phase") else "none"
		var in_recovery := phase == "recovery"
		if tleaf and tleaf.get("_in_recovery") == true:
			in_recovery = true # blast/hadouken na recovery pos-animacao (recovery_frames)
		if tleaf and String(tleaf.get("type_dim")) == "shoryuken" \
			and "Airborne" in ttags and target.velocity.y > 0.0:
			in_recovery = true # flash/shoryuken descendo: janela de punish
		ctx["target_attacking"] = "Attacking" in ttags
		ctx["target_blocking"] = "Blocking" in ttags
		ctx["target_hurt"] = "Hurt" in ttags or "Juggling" in ttags
		ctx["target_knockdown"] = "Knockdown" in ttags
		ctx["target_airborne"] = "Airborne" in ttags
		ctx["target_state"] = String(tleaf.name) if tleaf else ""
		ctx["target_phase"] = phase
		ctx["target_recovery"] = "Attacking" in ttags and in_recovery
		ctx["target_cornered"] = target.has_method("wall_side") \
			and float(target.wall_side()) != 0.0
		var tinput = target.get_component("InputComponent") \
			if target.has_method("get_component") else null
		var away := signf(target.global_position.x - fighter.global_position.x) \
			if fighter else 0.0
		ctx["target_holding_back"] = tinput != null and away != 0.0 \
			and tinput.get_movement_direction().x * away > 0.5
	return ctx


# Throw normal = composto LK+HP (decisão do Everton), dois botões no
# mesmo frame via "actions", igual ao dash.
func _throw() -> Dictionary:
	_throw_cooldown = 45
	return {"direction": Vector2.ZERO, "action": "",
		"actions": ["kick_light", "punch_heavy"]}

# Tendencias da personalidade modulam as chances base do nivel:
# pressionador confirma combo e throw mais; defensivo, menos. O
# nivel continua sendo o teto de competencia (Facil nao vira
# Difícil so por ser agressivo).
func _effective_pressure() -> float:
	return pressure_chance * clampf(0.35 + 0.65 * ai_aggression, 0.0, 1.0)

func _effective_punish() -> float:
	return pressure_chance * clampf(0.3 + 0.7 * ai_punish_tendency, 0.0, 1.0)

func _effective_throw() -> float:
	return throw_chance * clampf(0.3 + 0.7 * ai_throw_tendency, 0.0, 1.0)

# Atraso de reação da pressão por nível (frames): Difícil converte
# quase na hora, Fácil percebe tarde e muitas vezes perde a janela.
func _pressure_react_frames() -> int:
	return [16, 7, 2][level]

# 214+LK (Tatsumaki): avanca girando, bom follow-up quando o knockback
# do leve empurra o oponente pra fora do alcance do forte.
func _queue_tatsumaki(facing: float) -> void:
	_motion_queue = [
		[Vector2(0, 1), ""], [Vector2(0, 1), ""],
		[Vector2(-facing, 1), ""], [Vector2(-facing, 1), ""],
		[Vector2(-facing, 0), "kick_light"],
	]

# Follow-up de combo quando o golpe atual conectou (hit-confirm):
# leve -> forte (tier sobe, cancel legal); forte -> especial em
# motion (Balanced: 236+LP; Zoner nao tem especial instantaneo de
# perto, entao o combo dele termina no forte e volta pra pressao).
func _combo_followup(facing: float, context: Dictionary) -> Dictionary:
	var tier := int(context.get("self_tier", 1))
	if tier <= 1:
		if character_id != "zoner" and _rng.randf() < 0.5:
			_queue_tatsumaki(facing)
			return {"direction": Vector2(0, 1), "action": ""}
		var heavy := "punch_heavy" if _rng.randf() < 0.6 else "kick_heavy"
		return {"direction": Vector2(facing, 0), "action": heavy}
	if tier == 2 and character_id != "zoner":
		# Tatsumaki, nao hadouken: o frente segurado do avanco faz o
		# 236 virar 623 (shoryuken tem prioridade e a janela e 600ms),
		# e o shoryuken no vazio e punido por muito tempo.
		_queue_tatsumaki(facing)
		return {"direction": Vector2(0, 1), "action": ""}
	return {}

# Punish de recovery ao alcance: de perto, forte direto; de media
# distancia, dash pra entrar e golpe leve ja enfileirado atras dele.
func _punish(distance: float, facing: float) -> Dictionary:
	if distance <= pressure_range:
		var heavy := "punch_heavy" if _rng.randf() < 0.6 else "kick_heavy"
		return {"direction": Vector2(facing, 0), "action": heavy}
	if distance <= poke_range:
		return {"direction": Vector2(facing, 1), "action": "kick_light"}
	_motion_queue.clear()
	for i in 12:
		_motion_queue.append([Vector2(facing, 0), ""])
	_motion_queue.append([Vector2(facing, 0), "punch_light"])
	return _dash_forward(facing)

# Decisão pura/testável. Retorna {"direction": Vector2, "action": String}
# (e "actions": Array quando são dois botões no mesmo frame, dash).
# facing = sinal pra onde o lutador da IA olha (1 direita, -1 esquerda).
# projectile_distance = distância do projétil vindo (INF = nenhum).
func decide(distance: float, facing: float, target_attacking: bool,
		projectile_distance: float = INF,
		self_neutral: bool = true,
		context: Dictionary = {}) -> Dictionary:
	if projectile_distance <= projectile_react_range and _rng.randf() < block_chance:
		if _rng.randf() < jump_over_chance \
				and projectile_distance >= jump_min_range \
				and projectile_distance <= jump_trigger_range:
			return {"direction": Vector2(facing, -1), "action": ""}
		return {"direction": Vector2(-facing, 0), "action": ""}
	# Combo confirmado: o golpe atual conectou, continua a rota em vez
	# de esperar a proxima decisao e deixar o oponente sair do hitstun.
	# target_hurt obrigatorio: projetil bloqueado tambem marca
	# hit-confirm no CancelComponent, e confirmar combo no block
	# (ou depender da ordem dos callbacks fisicos) e errado.
	if bool(context.get("self_hit_confirmed", false)) \
			and bool(context.get("self_attacking", false)) \
			and bool(context.get("target_hurt", false)) \
			and distance <= close_range * 1.3 \
			and _rng.randf() < _effective_pressure():
		var follow := _combo_followup(facing, context)
		if not follow.is_empty():
			return follow
	# Punish: oponente em recovery (blast/flash) ao alcance e a IA
	# livre — responde com golpe em vez de so bloquear/esperar.
	if bool(context.get("target_recovery", false)) and self_neutral \
			and distance <= punish_range \
			and _rng.randf() < _effective_punish():
		return _punish(distance, facing)
	if target_attacking and distance <= close_range * 1.4 and _rng.randf() < block_chance:
		return {"direction": Vector2(-facing, 0), "action": ""}
	if distance > far_range:
		# Quem nao mantem distancia fecha primeiro: trocar projetil
		# de longe com um zoner e perder devagar (blast e mais rapido).
		if _wants_advance_dash(self_neutral, distance):
			return _dash_forward(facing)
		# Hadouken so de longe de verdade: a media/queima-roupa ele e
		# punivel e desperdica a aproximacao conquistada. Quem prefere
		# distancia longa solta especial mais; pressionador, menos.
		if _rng.randf() < special_chance * (0.7 + 0.6 * ai_retreat_tendency):
			if character_id == "zoner":
				_queue_zoner_blast(facing)
				return {"direction": Vector2(-facing, 0), "action": ""}
			_queue_hadouken(facing)
			return {"direction": Vector2(-facing, 1), "action": ""}
		return {"direction": Vector2(facing, 0), "action": ""}
	if distance > poke_range:
		# Media distancia sem projetil vindo (ex.: zoner em recovery/
		# charge): dash pra entrar no alcance de pressao em vez de
		# caminhar devagar ate o proximo blast. Oponente caido ou no
		# canto: continua avancando pra manter a pressao (oki/canto),
		# sem recuar nem resetar pra longe.
		if _wants_advance_dash(self_neutral, distance):
			return _dash_forward(facing)
		# Perto demais pra personalidade (ex.: Zoner a 300px querendo
		# 560): recua segurando tras, que tambem carrega o blast.
		# Nao recua com oponente caido/no canto nem encurralado.
		if distance < ai_preferred_distance * 0.7 \
				and not bool(context.get("target_knockdown", false)) \
				and not bool(context.get("target_cornered", false)) \
				and not bool(context.get("self_cornered", false)) \
				and _rng.randf() < ai_retreat_tendency:
			return {"direction": Vector2(-facing, 0), "action": ""}
		return {"direction": Vector2(facing, 0), "action": ""}
	if distance > pressure_range:
		# Fora do alcance dos normais em pe (~140px) mas dentro do
		# poke baixo (~180px): chute baixo agachado (low, fura block
		# em pe) ou segue entrando — nunca golpe em pe no vazio.
		if self_neutral and _rng.randf() < aggression:
			return {"direction": Vector2(facing, 1), "action": "kick_light"}
		return {"direction": Vector2(facing, 0), "action": ""}
	# Alcance de pressao de verdade.
	if bool(context.get("target_knockdown", false)):
		# Oki: fica colado e acorda o oponente com meaty/throw.
		if String(context.get("target_state", "")) == "WakeupState" \
				and _rng.randf() < _effective_pressure():
			return {"direction": Vector2(facing, 0), "action": "punch_light"}
		return {"direction": Vector2(facing, 0), "action": ""}
	if _rng.randf() >= aggression:
		# Fácil recua as vezes; mas com oponente no canto nao entrega
		# a posicao conquistada.
		if bool(context.get("target_cornered", false)):
			return {"direction": Vector2(facing, 0), "action": ""}
		return {"direction": Vector2(-facing, 0), "action": ""}
	# Contra quem bloqueia muito (ou esta em blockstun agora), throw
	# fura a guarda: LK+HP a queima-roupa, com cooldown pra nao virar
	# spam de grab.
	var target_blocking := bool(context.get("target_blocking", false)) \
		or bool(context.get("target_holding_back", false)) \
		or bool(context.get("target_cornered", false)) \
		or _target_block_frames >= 20
	if self_neutral and distance <= throw_range and _throw_cooldown <= 0 \
			and target_blocking and _rng.randf() < _effective_throw():
		return _throw()
	if ai_retreat_tendency >= 0.6:
		# Personalidade defensiva de perto (Zoner): poke leve pra
		# criar espaco ou recua segurando tras (que tambem carrega o
		# blast), na proporcao da tendencia a recuo. Sem mix de pressao.
		if _rng.randf() < ai_retreat_tendency:
			return {"direction": Vector2(-facing, 0), "action": ""}
		return {"direction": Vector2(facing, 0), "action": "punch_light"}
	# Mix de pressao: leve pra abrir (e confirmar combo), baixo pra
	# furar block em pe, forte pra dano/chip de guard.
	var roll := _rng.randf()
	if roll < 0.45:
		return {"direction": Vector2(facing, 0),
			"action": "punch_light" if _rng.randf() < 0.6 else "kick_light"}
	if roll < 0.7:
		return {"direction": Vector2(facing, 1), "action": "kick_light"}
	return {"direction": Vector2(facing, 0),
		"action": "punch_heavy" if _rng.randf() < 0.6 else "kick_heavy"}

# Zoner da IA: segura Tras o bastante pra carga (600ms) e solta Frente+soco.
func _queue_zoner_blast(facing: float) -> void:
	_motion_queue.clear()
	for i in 42:
		_motion_queue.append([Vector2(-facing, 0), ""])
	_motion_queue.append([Vector2(facing, 0), "punch_light"])

func _queue_hadouken(facing: float) -> void:
	# Espera em down-back ate o "frente" do avanco sair da janela de
	# 600ms do shoryuken; senao F + D,DF,F vira 623 e sai shoryuken
	# no lugar do hadouken (a IA passava a luta inteira nisso).
	_motion_queue.clear()
	for i in 38:
		_motion_queue.append([Vector2(-facing, 1), ""])
	_motion_queue.append_array([
		[Vector2(0, 1), ""], [Vector2(0, 1), ""],
		[Vector2(facing, 1), ""], [Vector2(facing, 1), ""],
		[Vector2(facing, 0), "punch_light"],
	])

# Chamado 1x por frame de física pelo MatchManager.
# projectile_distance = distância do projétil do oponente vindo em
# direção à IA (INF = nenhum), ver incoming_projectile_distance().
func tick(distance: float, facing: float, target_attacking: bool,
		projectile_distance: float = INF,
		self_neutral: bool = true,
		context: Dictionary = {}) -> Dictionary:
	_dash_cooldown = maxi(0, _dash_cooldown - 1)
	_throw_cooldown = maxi(0, _throw_cooldown - 1)
	if bool(context.get("target_blocking", false)):
		_target_block_frames += 1
	else:
		_target_block_frames = maxi(0, _target_block_frames - 2)
	var threat := projectile_distance <= projectile_react_range
	# Blast novo atras do anterior: a distancia salta pra cima sem a
	# ameaca sumir; sem resetar, a reacao era sorteada uma vez so pra
	# uma sequencia inteira de projeteis.
	if threat and _proj_threat_seen \
			and projectile_distance > _last_proj_distance + 180.0:
		_proj_threat_seen = false
	_last_proj_distance = projectile_distance
	if threat and not _proj_threat_seen:
		_proj_threat_seen = true
		_proj_will_block = _rng.randf() < block_chance
		# Da reação, uma fração pula por cima; o resto bloqueia.
		_proj_mode = "block"
		if _proj_will_block and ai_preferred_distance < far_range \
				and _rng.randf() < dodge_chance * (0.4 + 0.6 * ai_aggression):
			_proj_mode = "dodge"
		elif _proj_will_block and _rng.randf() < jump_over_chance:
			_proj_mode = "jump"
		_proj_react_timer = decision_interval_frames
		_proj_blocking = false
		_proj_jumped = false
		_proj_dodged = false
		_proj_air_attacked = false
		_proj_jump_timer = 0
	if threat and _proj_will_block:
		if _proj_react_timer > 0:
			# Ainda reagindo: mantém o que estava fazendo.
			_proj_react_timer -= 1
			return {"direction": _held_dir, "action": ""}
		_motion_queue.clear()
		if _proj_mode == "dodge" and not _proj_dodged:
			if projectile_distance > 520.0:
				_proj_blocking = true
				_held_dir = Vector2(-facing, 0)
				return {"direction": _held_dir, "action": ""}
			if projectile_distance >= 90.0 and not self_neutral:
				# Dashando/atacando agora: espera o neutro em vez de
				# desistir do dodge (segura tras enquanto isso).
				_proj_blocking = true
				_held_dir = Vector2(-facing, 0)
				return {"direction": _held_dir, "action": ""}
			if projectile_distance >= 90.0 and self_neutral:
				_proj_dodged = true
				_proj_blocking = false
				_advance_hold_frames = 55
				_held_dir = Vector2(facing, 0)
				return {"direction": _held_dir, "action": "",
					"actions": ["punch_light", "kick_heavy"]}
			_proj_mode = "block"
		if _proj_dodged:
			_held_dir = Vector2(facing, 0)
			return {"direction": _held_dir, "action": ""}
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
			# Jump-in: perto do oponente no ar, ataca em vez de cair
			# passivo na frente dele.
			if not _proj_air_attacked and distance <= 300.0 \
					and bool(context.get("self_airborne", false)):
				_proj_air_attacked = true
				_held_dir = Vector2(facing, 0)
				return {"direction": _held_dir, "action": "kick_heavy"}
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
		if _proj_blocking or _proj_jumped or _proj_dodged:
			_proj_blocking = false
			_proj_jumped = false
			_proj_dodged = false
			_proj_mode = ""
			_cooldown = 0 # decide de novo já no próximo frame (avança)
	# Avanco sustentado: dash emenda no Run segurando frente ate o
	# alcance de pressao (projetil perto interrompe via block acima).
	if _advance_hold_frames > 0:
		_advance_hold_frames -= 1
		if distance > pressure_range and projectile_distance > 500.0 \
				and not bool(context.get("self_attacking", false)):
			_held_dir = Vector2(facing, 0)
			return {"direction": _held_dir, "action": ""}
	# Janelas de pressao sao curtas (hitstun/recovery): checa todo
	# frame, com atraso de reacao por nivel, em vez de esperar o
	# intervalo de decisao. Rola uma vez por episodio.
	var combo_window := bool(context.get("self_hit_confirmed", false)) \
		and bool(context.get("self_attacking", false)) \
		and bool(context.get("target_hurt", false)) \
		and distance <= close_range * 1.3
	if combo_window and not _combo_episode_done:
		if _combo_react_timer < 0:
			_combo_react_timer = _pressure_react_frames()
			if _rng.randf() >= _effective_pressure():
				_combo_episode_done = true
		if not _combo_episode_done:
			if _combo_react_timer > 0:
				_combo_react_timer -= 1
			else:
				_combo_episode_done = true
				var follow := _combo_followup(facing, context)
				if not follow.is_empty():
					_held_dir = follow["direction"]
					return follow
	if not combo_window:
		_combo_episode_done = false
		_combo_react_timer = -1
	var punish_window := bool(context.get("target_recovery", false)) \
		and self_neutral and distance <= punish_range \
		and projectile_distance > jump_min_range
	if punish_window and not _punish_episode_done:
		if _punish_react_timer < 0:
			_punish_react_timer = _pressure_react_frames()
			if _rng.randf() >= _effective_punish():
				_punish_episode_done = true
		if not _punish_episode_done:
			if _punish_react_timer > 0:
				_punish_react_timer -= 1
			else:
				_punish_episode_done = true
				var punish := _punish(distance, facing)
				_held_dir = punish["direction"]
				return punish
	if not punish_window:
		_punish_episode_done = false
		_punish_react_timer = -1
	if not _motion_queue.is_empty():
		var step: Array = _motion_queue.pop_front()
		_held_dir = step[0]
		return {"direction": step[0], "action": step[1]}
	_cooldown -= 1
	if _cooldown <= 0:
		_cooldown = decision_interval_frames
		var d := decide(distance, facing, target_attacking, INF, self_neutral, context)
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
