class_name Fighter
extends Node2D

# Lutador como no visual + estado de simulacao em ponto fixo
# (determinismo etapa 4): nao e mais corpo fisico da engine. Posicao/velocidade autoritativas sao sim_pos /
# sim_vel (Vector2i, 1024 subpixels por pixel, velocidade em
# subpixels por segundo); este Node2D so exibe, sincronizado a
# partir do estado fixo. A integracao (chao/parede/pushbox) e a
# deteccao de caixas rodam no SimPhysics, depois que os dois
# lutadores decidem o tick — integracao simultanea, sem o Player1
# mover antes do Opponent.
#
# Compatibilidade: `velocity` continua existindo como propriedade
# (le/escreve sim_vel quantizado) e atribuir `global_position`
# (teleporte/reset/teste) e adotado pro estado fixo no inicio do
# tick e da deteccao. is_on_floor()/is_on_wall() leem o resultado
# da ultima integracao, como liam o ultimo slide.

const SimPhysicsScript := preload("res://components/game/SimPhysics.gd")

@export var target_fighter: Fighter

# Fase F: personagem aplicado (CharacterData). Default "balanced" pra
# qualquer cena/teste que nao passe pela selecao continuar igual.
var character_data: CharacterData = null
var character_id: String = "balanced"
# Stance de combate atual (dimensao declarada no CharacterData).
# Entra no snapshot pela reflexao de variaveis e no StateHash.
var current_stance_id: String = "base"
# Orcamento de combo no defensor (versao do autor, sem burst,
# 2026-12-26): medidor que enche ao levar hit em hitstun e so
# decai apos frames livre em neutro. Parametros no
# CharacterData; custo por golpe no .tres (combo_budget_cost,
# padrao 0 = comportamento atual). Entra no snapshot pela
# reflexao de variaveis e no StateHash.
var combo_budget_meter: int = 0
var combo_budget_neutral_count: int = 0
# Recuo transferido do canto: quando o defensor esta encostado
# na parede e o afastamento extra do orcamento nao cabe, quem
# recua e o atacante, com a mesma curva de decay do knockback
# durante o hitstun do golpe.
var combo_budget_recoil_velocity_x: float = 0.0
var combo_budget_recoil_frames_left: int = 0
var combo_budget_recoil_total_frames: int = 0
# Cooldown declarativo por golpe e grupo (Granblue Fantasy
# Versus: Rising, 2026-12-27): timers inteiros por chave
# ("move:<nome>" sem grupo, "group:<grupo>" com grupo) e
# pendencias aguardando gatilho contato/fim_projetil.
# Padrao 0 nos .tres = comportamento atual. Entram no
# snapshot pela reflexao de variaveis e no StateHash.
var cooldown_timers: Dictionary = {}
var cooldown_pending: Dictionary = {}
# Golpe condicional declarativo de uso limitado (Mortal
# Kombat 11, Krushing Blow, 2026-12-28): usos consumidos
# por golpe na partida (persiste entre rounds, zera em
# partida nova), sequencia de whiffs por golpe e
# rastreio do golpe whiffs_seguidos em andamento. Padrao
# desligado nos .tres = comportamento atual. Entram no
# snapshot pela reflexao de variaveis e no StateHash.
var conditional_uses_consumed: Dictionary = {}
var conditional_whiff_streak: Dictionary = {}
var conditional_tracking: Dictionary = {}
# Status temporario empilhavel (Persona 4 Arena Ultimax,
# ailments, 2026-12-29): lista ordenada de efeitos ativos
# neste lutador, cada um {id, remaining, age, seq,
# clear_on_hit}. Regra/parametros no CharacterData
# (status_max_simultaneous/status_effects); declaracao por
# golpe no .tres (status_id/status_duration_frames/
# status_clear_on_hit, padrao desligado = comportamento
# atual). Entram no snapshot pela reflexao de variaveis e
# no StateHash (status_hash_part).
var active_statuses: Array = []
var status_next_seq: int = 0
# Janela de armadura declarativa por golpe (Tekken 8,
# Power Crush, 2026-12-30): hits de armadura restantes
# da execucao atual do golpe (armor_move_key =
# "golpe#enter_serial" da folha; execucao nova renova),
# e atraso de absorcao restante (frames com o relogio
# do golpe congelado apos absorver). Declaracao no .tres
# (armor_start_frame/armor_end_frame/armor_max_hits/
# armor_damage_multiplier/armor_vs/
# armor_absorb_delay_frames, padrao desligado =
# comportamento atual). Entram no snapshot pela reflexao
# de variaveis e no StateHash (armor_hash_part).
var armor_hits_remaining: int = 0
var armor_move_key: String = ""
var armor_delay_frames_left: int = 0
static var _combo_budget_recoil_curve: Curve = null
var _original_move_data: Dictionary = {}
var _base_sprite_modulate: Color = Color.WHITE
var _base_sprite_captured: bool = false

# VERIFIQUE O NOME DO SEU NÓ (Se é $Component ou $ComponentManager)
@onready var component_manager: Component = $Component
@onready var root_fsm: StateMachine = $Component/StateMachine

const ARENA_MIN_X: float = 45.0
const ARENA_MAX_X: float = 1875.0

# --- Estado fixo de simulacao ---
var sim_pos: Vector2i = Vector2i.ZERO
var sim_vel: Vector2i = Vector2i.ZERO
# Geometria do corpo (postura atual), escrita pelo PostureComponent.
var body_size_fixed: Vector2i = Vector2i(
	SimPhysicsScript.to_fixed(125.0), SimPhysicsScript.to_fixed(305.5))
var body_offset_fixed: Vector2i = Vector2i(
	0, SimPhysicsScript.to_fixed(-22.75))
var _sim_ready: bool = false
var _on_floor: bool = false
var _on_wall: bool = false
var _resto_x: int = 0
var _resto_y: int = 0
# Tick congelado por hitstop: decide nada e nao integra (o pushbox
# do outro ainda pode empurrar, como antes).
var _frozen_this_tick: bool = false

var velocity: Vector2:
	get:
		return SimPhysicsScript.vec_to_float(sim_vel)
	set(v):
		sim_vel = SimPhysicsScript.vec_to_fixed(v)

# Blueprint Fase F: air dash e wall cling, uma vez por tempo no ar.
var air_dash_used: bool = false
var wall_cling_used: bool = false

# Lado da parede do cenario encostada: -1 esquerda, +1 direita, 0 nenhuma.
# Paredes em x=-20/1940 (planos internos); corpo para perto de 45/1875.
func wall_side() -> float:
	sync_sim_from_node()
	if sim_pos.x <= SimPhysicsScript.to_fixed(ARENA_MIN_X + 55.0):
		return -1.0
	if sim_pos.x >= SimPhysicsScript.to_fixed(ARENA_MAX_X - 55.0):
		return 1.0
	return 0.0

# Trava de segurança: bloqueia _physics_process até a injeção dos componentes terminar.
var _is_ready_to_fight: bool = false

func is_ready_to_fight() -> bool:
	return _is_ready_to_fight

# Velocidade capturada imediatamente antes da integracao (usada por
# WallSplatComponent; nome herdado da era do slide da engine).
var pre_slide_velocity: Vector2 = Vector2.ZERO

func is_on_floor() -> bool:
	return _on_floor

func is_on_wall() -> bool:
	return _on_wall

func is_on_ceiling() -> bool:
	return false

# Adota uma posicao externa (global_position atribuida por
# teleporte/reset/teste) pro estado fixo. Sem mudanca externa, o
# no ja esta sincronizado e nada acontece.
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

# Teleporte explicito em ponto fixo (reset de round, treino).
func set_sim_position(pos: Vector2) -> void:
	sim_pos = SimPhysicsScript.vec_to_fixed(pos)
	_sim_ready = true
	_resto_x = 0
	_resto_y = 0
	sync_node_from_sim()

func _ready() -> void:
	sync_sim_from_node()
	# Espera exatamente 1 frame de física para garantir que TUDO foi inicializado
	# (Filhos, netos e variáveis)
	await get_tree().physics_frame
	_ignite_fsm()

# Função dedicada para ligar o motor em duas passagens seguras:
# Passagem 1 garante que TODOS os nós tenham fighter e sub_components registrados;
# Passagem 2 inicializa cada nó exatamente uma vez.
func _ignite_fsm() -> void:
	if root_fsm:
		if component_manager:
			_inject_fighter_recursive(component_manager)
			_init_recursive(component_manager)
		root_fsm.enter()
		_is_ready_to_fight = true
	else:
		print("❌ [Fighter] ERRO: root_fsm não encontrada no nó $Component/StateMachine")

func _inject_fighter_recursive(node: Node) -> void:
	if "fighter" in node:
		node.fighter = self
	if node is Component:
		node.sub_components.clear()
		node._register_sub_components(node)
	for child in node.get_children():
		_inject_fighter_recursive(child)

func _init_recursive(node: Node) -> void:
	if node.has_method("initialize_once"):
		node.initialize_once()
	elif node.has_method("_on_initialized"):
		node._on_initialized()
	for child in node.get_children():
		_init_recursive(child)

func _physics_process(delta: float) -> void:
	# 🚨 TRAVA DE SEGURANÇA: Se ainda não carregou, ignora a física!
	if not _is_ready_to_fight:
		return
	sync_sim_from_node()
	_frozen_this_tick = false

	# Pousou: air dash e wall cling disponiveis de novo no proximo pulo.
	if is_on_floor():
		air_dash_used = false
		wall_cling_used = false

	# CAPTURA SÍNCRONA: garante que o histórico tem os inputs deste frame ANTES
	# da FSM rodar. Roda mesmo durante hitstop pra não perder inputs bufferizados.
	# Sem isso, consume_action em macro-cancel falharia (o buffer ainda estaria
	# vazio porque _process roda depois de _physics_process no mesmo frame).
	var buffer = get_component("InputBufferComponent")
	if buffer:
		buffer.capture(delta)

	var hitstop = get_component("HitstopComponent")
	if hitstop and hitstop.is_stopped():
		_frozen_this_tick = true
		return

	_tick_cooldowns()
	_tick_conditional_tracking()
	_tick_statuses()
	# Atraso de absorcao da armadura: congela o relogio
	# do golpe (FSM nao atualiza) pelos frames declarados;
	# buffer ja capturou o input e os timers acima seguem.
	if armor_delay_frames_left > 0:
		armor_delay_frames_left -= 1
		_frozen_this_tick = true
		return

	# 🥊 A PONTE DE COMANDO:
	# Antes de rodar a física, perguntamos ao Buffer se há um soco/chute
	if buffer and root_fsm:
		# Pegamos as tags do estado atual (ex: "Neutral") para saber se podemos atacar
		var current_tags = root_fsm.get_tags()
		var move_payload = buffer.check_special_moves(current_tags)

		# Achou uma Query: passa pelo GATE DE TIER antes de mandar pra FSM.
		# O gate barra cancelamentos ilegais (ex: special de volta num normal).
		# Ver StateMachine.passes_cancel_gate.
		if not move_payload.is_empty() and root_fsm.passes_cancel_gate(move_payload.get("query", {})):
			root_fsm.enter(move_payload)
			# Os MoveComponents (NormalMoves/DashMove/etc) consomem o input que usam —
			# não dá pra limpar o buffer global aqui senão destrói inputs simultâneos (Pulo+Soco).

	_tick_combo_budget_decay()
	if root_fsm:
		root_fsm.physics_update(delta)
	_tick_combo_budget_recoil()
	# Sem integrar aqui: o SimPhysics integra os dois lutadores
	# juntos no fim do tick (etapa 4).

# Integracao manual de um tick (chamada pelo SimPhysics pros dois
# lutadores ao mesmo tempo): deslocamento velocidade/60 com resto
# acumulado, depois AABB do corpo contra chao e paredes. Contato
# zera a componente da velocidade, como o slide fazia.
func integrate_fixed(passos: int) -> void:
	sync_sim_from_node()
	if not _is_ready_to_fight or _frozen_this_tick:
		return
	pre_slide_velocity = velocity
	for i in passos:
		var passo_x: Array = SimPhysicsScript.integrate_axis(sim_vel.x, _resto_x)
		sim_pos.x += int(passo_x[0])
		_resto_x = int(passo_x[1])
		var passo_y: Array = SimPhysicsScript.integrate_axis(sim_vel.y, _resto_y)
		sim_pos.y += int(passo_y[0])
		_resto_y = int(passo_y[1])
		_collide_arena()
	sync_node_from_sim()

func _collide_arena() -> void:
	# Chao: fundo do corpo (centro+offset+meia altura) no plano.
	# Coordenadas dobradas pra meia altura impar nao perder precisao:
	# 2*pos_y = 2*chao - 2*offset_y - tamanho_y.
	var fundo2: int = 2 * (sim_pos.y + body_offset_fixed.y) + body_size_fixed.y
	if fundo2 >= 2 * SimPhysicsScript.FLOOR_Y and sim_vel.y >= 0:
		sim_pos.y = SimPhysicsScript.FLOOR_Y - body_offset_fixed.y \
			- body_size_fixed.y / 2
		# Tamanho impar em subpixel: o /2 trunca; compensa pra o
		# fundo ficar exatamente no plano em coordenada dobrada.
		if (2 * (sim_pos.y + body_offset_fixed.y) + body_size_fixed.y) \
				< 2 * SimPhysicsScript.FLOOR_Y:
			sim_pos.y += 1
		sim_vel.y = 0
		_resto_y = 0
		_on_floor = true
	else:
		_on_floor = fundo2 >= 2 * SimPhysicsScript.FLOOR_Y and sim_vel.y == 0
	# Paredes internas x=-20/1940.
	_on_wall = false
	var esquerda2: int = 2 * (sim_pos.x + body_offset_fixed.x) - body_size_fixed.x
	var direita2: int = 2 * (sim_pos.x + body_offset_fixed.x) + body_size_fixed.x
	if esquerda2 < 2 * SimPhysicsScript.WALL_LEFT_X:
		sim_pos.x = SimPhysicsScript.WALL_LEFT_X - body_offset_fixed.x \
			+ body_size_fixed.x / 2
		if (2 * (sim_pos.x + body_offset_fixed.x) - body_size_fixed.x) \
				< 2 * SimPhysicsScript.WALL_LEFT_X:
			sim_pos.x += 1
		if sim_vel.x < 0:
			sim_vel.x = 0
			_resto_x = 0
		_on_wall = true
	elif direita2 > 2 * SimPhysicsScript.WALL_RIGHT_X:
		sim_pos.x = SimPhysicsScript.WALL_RIGHT_X - body_offset_fixed.x \
			- body_size_fixed.x / 2
		if (2 * (sim_pos.x + body_offset_fixed.x) + body_size_fixed.x) \
				> 2 * SimPhysicsScript.WALL_RIGHT_X:
			sim_pos.x -= 1
		if sim_vel.x > 0:
			sim_vel.x = 0
			_resto_x = 0
		_on_wall = true

# Depois da integracao+pushbox, no mesmo tick: reacoes que antes
# rodavam nos componentes filhos logo apos o slide do proprio
# lutador (wall splat, fim do pulo ativo, facing/proximity).
func after_integration() -> void:
	if not _is_ready_to_fight:
		return
	var splat = get_component("WallSplatComponent")
	if splat and splat.has_method("check_after_integration"):
		splat.check_after_integration()
	var movement = get_component("MovementComponent")
	if movement and movement.has_method("after_integration"):
		movement.after_integration()
	var facing = get_component("FacingComponent")
	if facing and facing.has_method("update_after_integration"):
		facing.update_after_integration()

# ==========================================
# Fase F: aplicar personagem (CharacterData)
# ==========================================
# Troca identidade sem trocar de cena: cor do sprite, move_data dos
# estados listados em move_data_overrides (restaurando os originais ao
# voltar pro personagem sem overrides), o id que gateia os moves
# exclusivos no InputBuffer e a vida maxima do personagem (pacote 4:
# Zoner 900, Balanced 1000). Nao mexe em velocidade/numeros base.
func apply_character(data: CharacterData) -> void:
	if data == null:
		return
	character_data = data
	character_id = data.character_id
	reset_stance()
	reset_combo_budget()
	reset_cooldowns()
	reset_conditional_match()
	reset_statuses()
	reset_armor()
	var health := get_component("HealthComponent") as HealthComponent
	if health:
		health.set_max_health(data.max_health)
	var sprite := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sprite:
		if not _base_sprite_captured:
			_base_sprite_modulate = sprite.self_modulate
			_base_sprite_captured = true
		sprite.self_modulate = _base_sprite_modulate * data.tint
	_apply_move_data_overrides(data.move_data_overrides)
	var postura = get_component("PostureComponent")
	if postura and postura.has_method("apply_character_hurt"):
		postura.apply_character_hurt(data)
	if postura and postura.has_method("apply_character_sprite"):
		postura.apply_character_sprite(data)

func _apply_move_data_overrides(overrides: Dictionary) -> void:
	var states: Array = []
	_collect_states(self, states)
	for state in states:
		var state_name := String(state.name)
		if not _original_move_data.has(state_name):
			_original_move_data[state_name] = state.move_data
		var target_path := String(overrides.get(state_name, ""))
		if target_path != "":
			var novo := load(target_path) as MoveData
			if novo and state.move_data != novo:
				state.move_data = novo
				state._apply_move_data()
		elif state.move_data != _original_move_data[state_name]:
			state.move_data = _original_move_data[state_name]
			state._apply_move_data()

func _collect_states(node: Node, out: Array) -> void:
	if node is State:
		out.append(node)
	for child in node.get_children():
		_collect_states(child, out)


# ==========================================
# Stance de combate (dimensao declarada em dados)
# ==========================================
# A troca so acontece em estado neutro declarado
# (stance_switch_states) e com tier 0: ataque, hitstun,
# blockstun, K.O. e dodge (tier >= 1) recusam. Sem input novo
# nesta etapa: Balanced/Zoner tem stance unica; o metodo e a
# API testavel pro lutador futuro de postura.

func reset_stance() -> void:
	current_stance_id = character_data.initial_stance \
		if character_data else "base"

func stance_allows_move(move_name: String) -> bool:
	if character_data == null:
		return true
	return check_condition("golpe_no_pool", {"move": move_name})

func can_switch_stance(stance_id: String) -> bool:
	if character_data == null or not character_data.has_stance(stance_id):
		return false
	if stance_id == current_stance_id:
		return true
	return check_condition("pode_trocar_stance")

# ==========================================
# Condicoes nomeadas com escopo (registro do Fray)
# ==========================================
# check_condition le a condicao pelo nome (pre-requisito: o
# gate decide). condition_advance_ready so e verdadeiro se a
# condicao foi declarada como avanco em condition_usage E esta
# verdadeira agora: pre-requisito nao dispara sozinho.
# Declaracao em CharacterData.conditions (global) com
# sobrescrita local por stance; leitura derivada de estado ja
# snapshotado, sem estado proprio no registro.

func check_condition(cond_name: String,
		context: Dictionary = {}) -> bool:
	return ConditionRegistry.evaluate(self, cond_name, context)

func condition_advance_ready(cond_name: String,
		context: Dictionary = {}) -> bool:
	if not ConditionRegistry.is_advance(character_data, cond_name):
		return false
	return check_condition(cond_name, context)

func switch_stance(stance_id: String) -> bool:
	if not can_switch_stance(stance_id):
		return false
	current_stance_id = stance_id
	return true

# ==========================================
# Orcamento de combo no defensor (sem burst)
# ==========================================
# O medidor enche com o combo_budget_cost do golpe que acerta
# em hitstun (block/whiff nao enchem) e so comeca a esvaziar
# apos combo_budget_neutral_frames frames livre em neutro
# (sem tag de reacao e sem atacar), decaindo
# combo_budget_decay_per_frame por frame. Voltar a levar hit
# zera o contador de neutro. Se um hit chegar com o medidor
# no teto ou acima (reset antes de esvaziar), quem resolve o
# golpe aplica combo_budget_damage_factor no dano e
# combo_budget_pushback_factor no afastamento; no canto, o
# extra que nao cabe vira recuo do atacante
# (start_combo_budget_recoil). Fatores 1.0 e custo 0 nos
# dados reais: comportamento atual identico.

func combo_budget_cap() -> int:
	return int(character_data.combo_budget_cap) \
		if character_data else 100

func combo_budget_above_cap() -> bool:
	var cap := combo_budget_cap()
	return cap > 0 and combo_budget_meter >= cap

func combo_budget_damage_factor() -> float:
	if not combo_budget_above_cap():
		return 1.0
	return float(character_data.combo_budget_damage_factor) \
		if character_data else 1.0

func combo_budget_pushback_factor() -> float:
	if not combo_budget_above_cap():
		return 1.0
	return float(character_data.combo_budget_pushback_factor) \
		if character_data else 1.0

func reset_combo_budget() -> void:
	combo_budget_meter = 0
	combo_budget_neutral_count = 0
	combo_budget_recoil_velocity_x = 0.0
	combo_budget_recoil_frames_left = 0
	combo_budget_recoil_total_frames = 0

# Registra um hit que colocou/manteve este lutador em hitstun.
# Os fatores valem pelo medidor ANTES deste hit encher: o hit
# que cruza o teto ainda rende normal, o seguinte (inclusive
# reset) ja rende reduzido/afastado. Devolve o que quem
# resolve o golpe deve aplicar.
func register_combo_budget_hit(cost: int) -> Dictionary:
	var result := {
		"above_cap": combo_budget_above_cap(),
		"damage_factor": combo_budget_damage_factor(),
		"pushback_factor": combo_budget_pushback_factor(),
		"cap": combo_budget_cap(),
	}
	combo_budget_meter += maxi(cost, 0)
	combo_budget_neutral_count = 0
	# Levar hit interrompe o proprio recuo transferido (trade):
	# o knockback do estado de hurt manda na velocidade.
	combo_budget_recoil_velocity_x = 0.0
	combo_budget_recoil_frames_left = 0
	combo_budget_recoil_total_frames = 0
	result["meter"] = combo_budget_meter
	return result

func _tick_combo_budget_decay() -> void:
	if combo_budget_meter <= 0:
		combo_budget_neutral_count = 0
		return
	var tags: Array = root_fsm.get_tags() if root_fsm else []
	for reaction in ["Hurt", "Juggling", "Blocking", "Knockdown",
			"Thrown", "KO", "Dizzy", "GuardBroken", "WallSplat",
			"TechRecovery"]:
		if reaction in tags:
			combo_budget_neutral_count = 0
			return
	if "Attacking" in tags:
		return # atacando: pausa a contagem, nao zera
	combo_budget_neutral_count += 1
	var neutral_frames := int(
		character_data.combo_budget_neutral_frames) \
		if character_data else 30
	if combo_budget_neutral_count > neutral_frames:
		var decay := int(
			character_data.combo_budget_decay_per_frame) \
			if character_data else 2
		combo_budget_meter = maxi(0,
			combo_budget_meter - maxi(decay, 0))
		if combo_budget_meter <= 0:
			combo_budget_neutral_count = 0

# Distancia que um pushback de velocidade inicial `vel`
# percorre durante o hitstun com a curva de decay do
# knockback (amostrada por frame). Serve pra saber quanto do
# afastamento extra cabe antes da parede.
static func combo_budget_pushback_travel(vel: float,
		hitstun_sec: float) -> float:
	var frames := maxi(1, int(round(hitstun_sec * 60.0)))
	var curve := _recoil_curve()
	var travel := 0.0
	for i in frames:
		var progress := float(i) / float(frames)
		travel += absf(vel) * curve.sample_baked(progress) / 60.0
	return travel

static func _recoil_curve() -> Curve:
	if _combo_budget_recoil_curve == null:
		_combo_budget_recoil_curve = \
			PhysicsCurves.create_knockback_decay_curve()
	return _combo_budget_recoil_curve

func start_combo_budget_recoil(velocity_x: float,
		frames: int) -> void:
	if velocity_x == 0.0 or frames <= 0:
		return
	combo_budget_recoil_velocity_x = velocity_x
	combo_budget_recoil_frames_left = frames
	combo_budget_recoil_total_frames = frames

func _tick_combo_budget_recoil() -> void:
	if combo_budget_recoil_frames_left <= 0:
		return
	var total := maxi(combo_budget_recoil_total_frames, 1)
	var progress := 1.0 - float(combo_budget_recoil_frames_left) \
		/ float(total)
	var decay := _recoil_curve().sample_baked(
		clampf(progress, 0.0, 1.0))
	velocity = Vector2(
		combo_budget_recoil_velocity_x * decay, velocity.y)
	combo_budget_recoil_frames_left -= 1
	if combo_budget_recoil_frames_left <= 0:
		combo_budget_recoil_velocity_x = 0.0
		combo_budget_recoil_total_frames = 0


# ==========================================
# Cooldown declarativo por golpe e grupo
# ==========================================
# Disponibilidade temporal declarada no .tres do golpe
# (cooldown_frames/cooldown_group/cooldown_start, padrao
# neutro 0). Golpe ou grupo em cooldown (timer rodando ou
# pendencia aguardando gatilho) e recusado no gate de cancel
# e em transicao direta, sem gastar medidor nem carga e sem
# entrar em estado de ataque. Timer em frames inteiros,
# decrementado no inicio do tick (hitstop pausa, igual ao
# decaimento do orcamento de combo): bloqueia exatamente
# cooldown_frames ticks apos o gatilho. Reset de round zera.

func reset_cooldowns() -> void:
	cooldown_timers.clear()
	cooldown_pending.clear()

static func cooldown_key_for_state(state) -> String:
	var group := String(state.get("cooldown_group")) \
		if state and state.get("cooldown_group") != null else ""
	if group != "":
		return "group:" + group
	return "move:" + String(state.name)

func cooldown_remaining_for_state(state) -> int:
	if state == null:
		return 0
	return int(cooldown_timers.get(
		cooldown_key_for_state(state), 0))

func cooldown_is_pending_for_state(state) -> bool:
	if state == null:
		return false
	return cooldown_pending.has(cooldown_key_for_state(state))

func cooldown_allows_state(state) -> bool:
	if state == null:
		return true
	var tier := int(state.get("cancel_tier_dim")) \
		if state.get("cancel_tier_dim") != null else 0
	if tier < 1 or tier > 4:
		return true
	if int(state.get("cooldown_frames")) <= 0 \
			and String(state.get("cooldown_group")) == "":
		return true
	var key := cooldown_key_for_state(state)
	return int(cooldown_timers.get(key, 0)) <= 0 \
		and not cooldown_pending.has(key)

# Leitura por query (moves de carga conferem antes de
# consumir a carga: recusa nao gasta carga).
func cooldown_allows_query(query: Dictionary) -> bool:
	if root_fsm == null:
		return true
	var leaf = root_fsm._simulate_leaf_routing(query)
	return cooldown_allows_state(leaf)

# Golpe entrou de fato (StateMachine.change_state na folha):
# "uso" arma o timer ja; "contato"/"fim_projetil" registram
# pendencia, que tambem bloqueia ate o gatilho ou a limpeza.
func note_cooldown_move_used(state) -> void:
	if state == null:
		return
	var frames := int(state.get("cooldown_frames")) \
		if state.get("cooldown_frames") != null else 0
	if frames <= 0:
		return
	var key := cooldown_key_for_state(state)
	var start := String(state.get("cooldown_start"))
	if start == "contato" or start == "fim_projetil":
		cooldown_pending[key] = {
			"frames": frames,
			"start": start,
			"move": String(state.name),
			"group": String(state.get("cooldown_group")),
			"spawn_tick": int(state.get("spawn_tick")) \
				if state.get("spawn_tick") != null else 0,
		}
	else:
		cooldown_timers[key] = frames

# Contato confirmado (hit/block/trade) do golpe nomeado:
# pendencia "contato" vira timer. Chamado pelo
# CancelComponent (confirm_hit/confirm_block).
func notify_cooldown_contact(move_name: String) -> void:
	if move_name == "":
		return
	for key in cooldown_pending.keys():
		var pend: Dictionary = cooldown_pending[key]
		if String(pend.get("start", "")) == "contato" \
				and String(pend.get("move", "")) == move_name:
			cooldown_timers[key] = int(pend.get("frames", 0))
			cooldown_pending.erase(key)

# Projetil do golpe nomeado sumiu (contato, clash, chao ou
# fora da arena): pendencia "fim_projetil" vira timer e
# pendencia "contato" do mesmo golpe limpa sem cooldown
# (saiu sem conectar = whiff). Chamado pelo projetil.
func notify_cooldown_projectile_end(move_name: String) -> void:
	if move_name == "":
		return
	for key in cooldown_pending.keys():
		var pend: Dictionary = cooldown_pending[key]
		if String(pend.get("move", "")) != move_name:
			continue
		if String(pend.get("start", "")) == "fim_projetil":
			cooldown_timers[key] = int(pend.get("frames", 0))
		cooldown_pending.erase(key)

func _cooldown_projectile_alive(move_name: String) -> bool:
	var pai := get_parent()
	if pai == null:
		return false
	for child in pai.get_children():
		if child is HadoukenProjectile \
				and child.is_active() \
				and child.owner_fighter() == self \
				and String(child.source_move_name) == move_name:
			return true
	return false

func _tick_cooldowns() -> void:
	if cooldown_timers.is_empty() and cooldown_pending.is_empty():
		return
	for key in cooldown_timers.keys():
		var left := int(cooldown_timers[key]) - 1
		if left <= 0:
			cooldown_timers.erase(key)
		else:
			cooldown_timers[key] = left
	if cooldown_pending.is_empty():
		return
	# Pendencia cujo gatilho nunca vem limpa sem cooldown:
	# golpe corpo-a-corpo que saiu da folha sem contato
	# (whiff/cancel/interrupcao) e golpe de projetil que
	# saiu sem projetil vivo (interrompido antes do spawn).
	var leaf = root_fsm.get_active_leaf() if root_fsm else null
	var leaf_name := String(leaf.name) if leaf else ""
	for key in cooldown_pending.keys():
		var pend: Dictionary = cooldown_pending[key]
		var move_name := String(pend.get("move", ""))
		if move_name == leaf_name:
			continue
		if int(pend.get("spawn_tick", 0)) > 0 \
				and _cooldown_projectile_alive(move_name):
			continue
		cooldown_pending.erase(key)

# Leitura ordenada pra hash/painel: "chave=restante" dos
# timers e "chave~gatilho" das pendencias.
func cooldown_hash_part() -> String:
	var partes: Array[String] = []
	var keys: Array = cooldown_timers.keys()
	keys.sort()
	for key in keys:
		partes.append("%s=%d" % [key, int(cooldown_timers[key])])
	var pkeys: Array = cooldown_pending.keys()
	pkeys.sort()
	for key in pkeys:
		partes.append("%s~%s" % [key,
			String(cooldown_pending[key].get("start", ""))])
	return ",".join(partes) if not partes.is_empty() else "-"

# ==========================================
# Golpe condicional de uso limitado
# ==========================================
# Variante fortalecida declarada no .tres do golpe
# (conditional_trigger/conditional_uses_per_match/
# conditional_damage_multiplier/conditional_launch, padrao
# desligado). Dispara sozinha no contato limpo quando o
# gatilho nomeado e cumprido, consumindo 1 uso da partida:
# persiste entre rounds, zera em partida nova
# (start_new_match/apply_character). Block, whiff e trade
# nao disparam nem consomem. Gatilhos:
# - "counter": defensor atacando, fora da recovery dele;
# - "punish": defensor na recovery do golpe dele;
# - "whiffs_seguidos": 3 whiffs seguidos do mesmo golpe
#   antes de acertar (contato hit/block/trade reseta a
#   sequencia; cancel/interrupcao sem contato conta whiff).
# Os nomes sao condicoes de contato avaliadas aqui com o
# contexto da resolucao; o registro de condicoes nomeadas
# (ConditionRegistry) le estado do proprio lutador no gate
# e nao tem contexto de contato, entao nao se aplica aqui.
# Efeito aplicado por quem resolve o golpe: multiplicador
# de dano apos scaling/triangulo/counter/orcamento
# (minimo 1) e/ou launch (knockback pra cima, reacao
# juggle; em throw o launch nao se aplica, so o dano).

const CONDITIONAL_WHIFFS_NEEDED := 3
const CONDITIONAL_LAUNCH_KNOCKBACK_Y := -450.0

func reset_conditional_match() -> void:
	conditional_uses_consumed.clear()
	conditional_whiff_streak.clear()
	conditional_tracking.clear()

# Round novo: usos da partida persistem; sequencia de
# whiffs e rastreio recomecam.
func reset_conditional_round() -> void:
	conditional_whiff_streak.clear()
	conditional_tracking.clear()

func conditional_uses_left(move_name: String,
		declared_uses: int) -> int:
	return maxi(0, declared_uses
		- int(conditional_uses_consumed.get(move_name, 0)))

func conditional_whiffs(move_name: String) -> int:
	return int(conditional_whiff_streak.get(move_name, 0))

# Golpe entrou de fato (StateMachine.change_state na
# folha): so whiffs_seguidos precisa rastrear o desfecho.
func note_conditional_move_used(state) -> void:
	if state == null:
		return
	if String(state.get("conditional_trigger")) \
			!= "whiffs_seguidos":
		return
	if int(state.get("conditional_uses_per_match")) <= 0:
		return
	conditional_tracking[String(state.name)] = {
		"contacted": false,
		"spawn_tick": int(state.get("spawn_tick")) \
			if state.get("spawn_tick") != null else 0,
	}

# Contato confirmado (hit/block/trade) do golpe nomeado:
# a sequencia de whiffs dele reseta quando o rastreio
# fechar. Chamado pelo CancelComponent.
func notify_conditional_contact(move_name: String) -> void:
	if conditional_tracking.has(move_name):
		conditional_tracking[move_name]["contacted"] = true

func _tick_conditional_tracking() -> void:
	if conditional_tracking.is_empty():
		return
	var leaf = root_fsm.get_active_leaf() if root_fsm else null
	var leaf_name := String(leaf.name) if leaf else ""
	for move_name in conditional_tracking.keys():
		if move_name == leaf_name:
			continue
		var track: Dictionary = conditional_tracking[move_name]
		if int(track.get("spawn_tick", 0)) > 0 \
				and _cooldown_projectile_alive(move_name):
			continue
		if bool(track.get("contacted", false)):
			conditional_whiff_streak[move_name] = 0
		else:
			conditional_whiff_streak[move_name] = \
				conditional_whiffs(move_name) + 1
		conditional_tracking.erase(move_name)

# Resolve o disparo num contato. context: is_blocking,
# trade, defender_attacking, defender_in_recovery (do
# snapshot da deteccao). Consome o uso so se disparar.
func resolve_conditional_hit(move_name: String,
		trigger: String, declared_uses: int,
		damage_multiplier: float, launch: bool,
		context: Dictionary) -> Dictionary:
	var result := {
		"fired": false,
		"damage_multiplier": 1.0,
		"launch": false,
		"uses_left": conditional_uses_left(move_name,
			declared_uses),
	}
	if trigger == "" or declared_uses <= 0 \
			or int(result["uses_left"]) <= 0:
		return result
	if bool(context.get("is_blocking", false)) \
			or bool(context.get("trade", false)):
		return result
	var attacking := bool(
		context.get("defender_attacking", false))
	var in_recovery := bool(
		context.get("defender_in_recovery", false))
	var cumpriu := false
	match trigger:
		"counter":
			cumpriu = attacking and not in_recovery
		"punish":
			cumpriu = in_recovery
		"whiffs_seguidos":
			cumpriu = conditional_whiffs(move_name) \
				>= CONDITIONAL_WHIFFS_NEEDED
	if not cumpriu:
		return result
	conditional_uses_consumed[move_name] = \
		int(conditional_uses_consumed.get(move_name, 0)) + 1
	result["fired"] = true
	result["damage_multiplier"] = damage_multiplier
	result["launch"] = launch
	result["uses_left"] = conditional_uses_left(move_name,
		declared_uses)
	return result

# Leitura ordenada pra hash: "golpe:consumidos/whiffs".
func conditional_hash_part() -> String:
	var nomes: Dictionary = {}
	for nome in conditional_uses_consumed.keys():
		nomes[nome] = true
	for nome in conditional_whiff_streak.keys():
		nomes[nome] = true
	for nome in conditional_tracking.keys():
		nomes[nome] = true
	if nomes.is_empty():
		return "-"
	var keys: Array = nomes.keys()
	keys.sort()
	var partes: Array[String] = []
	for nome in keys:
		partes.append("%s:%d/%d%s" % [nome,
			int(conditional_uses_consumed.get(nome, 0)),
			conditional_whiffs(nome),
			"~" if conditional_tracking.has(nome) else ""])
	return ",".join(partes)


# ==========================================
# Status temporario empilhavel (ailments)
# ==========================================
# Efeito temporario ortogonal a FSM, declarado por golpe
# no .tres (status_id/status_duration_frames/
# status_clear_on_hit, padrao desligado nos 64) e com
# regra/parametros no CharacterData do defensor
# (status_max_simultaneous, padrao 3, e status_effects).
# Aplica so no contato limpo e no grab conectado (block e
# tech nao aplicam; trade aplica nos dois lados).
# Empilhamento: status diferentes coexistem ate o maximo
# declarado; reaplicar o mesmo renova pela MAIOR duracao
# entre restante e nova (sem virar o mais novo); aplicar
# um novo acima do maximo empurra o mais antigo pra fora.
# O afetado se livra dos status com clear_on_hit ao
# acertar limpo o oponente (block/trade nao limpam; grab
# conectado limpa, tech nao). Timer em frames inteiros no
# inicio do tick (hitstop pausa, igual cooldown/orcamento);
# expira ao zerar. Reset de round limpa tudo. Efeitos:
# - veneno: tick_damage a cada tick_interval_frames, sem
#   matar (para em 1 HP);
# - trava_movimento: speed_multiplier em Walk/Run;
# - dreno_medidor: amount a cada tick_interval_frames,
#   transferido pro oponente (so o que realmente drenou).

const STATUS_IDS: Array = ["veneno", "trava_movimento",
	"dreno_medidor"]

func reset_statuses() -> void:
	active_statuses.clear()
	status_next_seq = 0

func status_max_simultaneous() -> int:
	return int(character_data.status_max_simultaneous) \
		if character_data else 3

func status_effect_params(status_id: String) -> Dictionary:
	if character_data \
			and typeof(character_data.status_effects) \
				== TYPE_DICTIONARY:
		var params = character_data.status_effects.get(
			status_id, {})
		if typeof(params) == TYPE_DICTIONARY:
			return params
	return {}

func has_status(status_id: String) -> bool:
	return status_remaining(status_id) > 0

func status_remaining(status_id: String) -> int:
	for entry in active_statuses:
		if String(entry.get("id", "")) == status_id:
			return int(entry.get("remaining", 0))
	return 0

# Aplica (ou renova) um status neste lutador. Id vazio/
# desconhecido ou duracao <= 0 nao aplica (desligado).
# Devolve true se o status ficou ativo.
func apply_status(status_id: String, duration_frames: int,
		clear_on_hit: bool = true) -> bool:
	if status_id == "" or duration_frames <= 0 \
			or not (status_id in STATUS_IDS):
		return false
	for entry in active_statuses:
		if String(entry.get("id", "")) == status_id:
			# Refresh pela maior duracao; idade/ordem
			# (seq) preservadas, clear segue a nova
			# declaracao.
			entry["remaining"] = maxi(
				int(entry.get("remaining", 0)),
				duration_frames)
			entry["clear_on_hit"] = clear_on_hit
			return true
	var maximo := status_max_simultaneous()
	if maximo <= 0:
		return false
	while active_statuses.size() >= maximo:
		# Empurra o mais antigo (menor seq) pra fora.
		var oldest := 0
		for i in active_statuses.size():
			if int(active_statuses[i].get("seq", 0)) \
					< int(active_statuses[oldest].get(
						"seq", 0)):
				oldest = i
		active_statuses.remove_at(oldest)
	active_statuses.append({
		"id": status_id,
		"remaining": duration_frames,
		"age": 0,
		"seq": status_next_seq,
		"clear_on_hit": clear_on_hit,
	})
	status_next_seq += 1
	return true

# Afetado acertou limpo: sai todo status clear_on_hit.
# Devolve quantos sairam.
func clear_statuses_on_hit() -> int:
	var removidos := 0
	for i in range(active_statuses.size() - 1, -1, -1):
		if bool(active_statuses[i].get(
				"clear_on_hit", true)):
			active_statuses.remove_at(i)
			removidos += 1
	return removidos

func status_speed_multiplier() -> float:
	if not has_status("trava_movimento"):
		return 1.0
	return float(status_effect_params("trava_movimento").get(
		"speed_multiplier", 1.0))

func _tick_statuses() -> void:
	if active_statuses.is_empty():
		return
	for i in range(active_statuses.size() - 1, -1, -1):
		var entry: Dictionary = active_statuses[i]
		entry["age"] = int(entry.get("age", 0)) + 1
		entry["remaining"] = int(
			entry.get("remaining", 0)) - 1
		_tick_status_effect(entry)
		if int(entry.get("remaining", 0)) <= 0:
			active_statuses.remove_at(i)

func _tick_status_effect(entry: Dictionary) -> void:
	var status_id := String(entry.get("id", ""))
	var params := status_effect_params(status_id)
	var interval := int(params.get(
		"tick_interval_frames", 0))
	if interval <= 0 or int(entry.get("age", 0)) % interval != 0:
		return
	match status_id:
		"veneno":
			var health = get_component("HealthComponent")
			if health:
				# Veneno nao mata: para em 1 HP.
				var dano := mini(
					int(params.get("tick_damage", 0)),
					maxi(0, int(health.current_health) - 1))
				if dano > 0:
					health.take_damage(dano)
		"dreno_medidor":
			var bar = get_component("MeterBar")
			if bar:
				var drenado := minf(
					float(params.get("amount", 0.0)),
					float(bar.current_value))
				if drenado > 0.0:
					bar.subtract(drenado)
					if target_fighter \
							and is_instance_valid(
								target_fighter):
						var alvo = target_fighter \
							.get_component("MeterBar")
						if alvo:
							alvo.add(drenado)

# Leitura ordenada pra hash/painel: "id:restante/idade#seq"
# na ordem de aplicacao (seq), com "!" se clear_on_hit.
func status_hash_part() -> String:
	if active_statuses.is_empty():
		return "-"
	var ordenados: Array = active_statuses.duplicate()
	ordenados.sort_custom(func(a, b):
		return int(a.get("seq", 0)) < int(b.get("seq", 0)))
	var partes: Array[String] = []
	for entry in ordenados:
		partes.append("%s:%d/%d#%d%s" % [
			String(entry.get("id", "")),
			int(entry.get("remaining", 0)),
			int(entry.get("age", 0)),
			int(entry.get("seq", 0)),
			"!" if bool(entry.get("clear_on_hit", true))
				else ""])
	return ",".join(partes)

# Texto curto pro painel F11: "veneno 180f, trava 90f" ou "-".
func status_text() -> String:
	if active_statuses.is_empty():
		return "-"
	var ordenados: Array = active_statuses.duplicate()
	ordenados.sort_custom(func(a, b):
		return int(a.get("seq", 0)) < int(b.get("seq", 0)))
	var partes: Array[String] = []
	for entry in ordenados:
		partes.append("%s %df" % [
			String(entry.get("id", "")),
			int(entry.get("remaining", 0))])
	return ", ".join(partes)

# ==========================================
# Janela de armadura declarativa (Tekken 8, Power
# Crush): o golpe em execucao declara nos dados uma
# janela de frames em que absorve hits de certos tipos
# tomando o dano sem hitstun nem interrupcao. Padrao
# desligado nos 64 golpes = comportamento atual.
# ==========================================

func reset_armor() -> void:
	armor_hits_remaining = 0
	armor_move_key = ""
	armor_delay_frames_left = 0

# Declaracao de armadura da folha ativa + frame atual
# do golpe (relogio do AttackComponent, do projetil ou
# state_frames, igual ao painel F11). {} se sem folha.
func current_armor_declaration() -> Dictionary:
	if not root_fsm or not root_fsm.has_method(
			"get_active_leaf"):
		return {}
	var leaf = root_fsm.get_active_leaf()
	if leaf == null:
		return {}
	var elapsed := int(leaf.get("state_frames"))
	var atk = get_component("AttackComponent")
	if atk and atk.has_method("current_move_state") \
			and atk.current_move_state() == leaf:
		elapsed = int(atk.clock_elapsed())
	elif leaf.get("_clock") != null:
		elapsed = int(leaf.get("_clock"))
	var key := "%s#%d" % [String(leaf.name),
		int(leaf.get("enter_serial"))]
	var max_hits := int(leaf.get("armor_max_hits"))
	var remaining := armor_hits_remaining \
		if armor_move_key == key else max_hits
	return {
		"key": key,
		"move": String(leaf.name),
		"elapsed": elapsed,
		"start": int(leaf.get("armor_start_frame")),
		"end": int(leaf.get("armor_end_frame")),
		"max_hits": max_hits,
		"remaining": remaining,
		"multiplier": float(
			leaf.get("armor_damage_multiplier")),
		"vs": String(leaf.get("armor_vs")),
		"delay": int(leaf.get(
			"armor_absorb_delay_frames")),
	}

# Tipos absorvidos: lista declarada ou o padrao do
# Power Crush (high,mid; baixo e throw vencem).
static func armor_levels(vs: String) -> Array:
	var levels: Array = []
	for token in vs.split(",", false):
		var t := token.strip_edges().to_lower()
		if t != "" and not (t in levels):
			levels.append(t)
	if levels.is_empty():
		return ["high", "mid"]
	return levels

# Candidato a absorver este strike, sem consumir:
# janela do golpe no frame da deteccao (snapshot),
# tipo declarado, hits restantes e mesma execucao.
# Block nunca e candidato (bloquear nao consome).
func armor_candidate(decl: Dictionary,
		attack_level: String,
		is_blocking: bool) -> bool:
	if is_blocking or decl.is_empty():
		return false
	if int(decl.get("max_hits", 0)) <= 0:
		return false
	var elapsed := int(decl.get("elapsed", -1))
	if elapsed < int(decl.get("start", 0)) \
			or elapsed > int(decl.get("end", 0)):
		return false
	if not (attack_level in armor_levels(
			String(decl.get("vs", "")))):
		return false
	if int(decl.get("remaining", 0)) <= 0:
		return false
	# A execucao declarada precisa ser a folha atual:
	# se outro golpe do lote ja interrompeu, nao absorve.
	var atual := current_armor_declaration()
	return not atual.is_empty() \
		and String(atual.get("key", "")) \
		== String(decl.get("key", ""))

# Consome 1 hit de armadura (chamado so quando o dano
# nao e letal: KO vence e nao consome). Renova os hits
# se e a primeira absorcao desta execucao e arma o
# atraso declarado. Retorna hits restantes, -1 se nao
# absorveu.
func consume_armor(decl: Dictionary) -> int:
	var key := String(decl.get("key", ""))
	if armor_move_key != key:
		armor_move_key = key
		armor_hits_remaining = int(
			decl.get("max_hits", 0))
	if armor_hits_remaining <= 0:
		return -1
	armor_hits_remaining -= 1
	armor_delay_frames_left = maxi(
		armor_delay_frames_left,
		int(decl.get("delay", 0)))
	return armor_hits_remaining

# Leitura pra hash/painel: "golpe#serial:restantes/atraso"
# ou "-" sem armadura em execucao.
func armor_hash_part() -> String:
	if armor_move_key == "":
		return "-"
	return "%s:%d/%d" % [armor_move_key,
		armor_hits_remaining, armor_delay_frames_left]

# Texto curto pro painel F11: declaracao do golpe atual
# e hits restantes, ou "-" desligado.
func armor_text() -> String:
	var decl := current_armor_declaration()
	if decl.is_empty() \
			or int(decl.get("max_hits", 0)) <= 0:
		return "-"
	return "janela %d-%df vs %s hits %d/%d dano x%.2f atraso %df" % [
		int(decl["start"]), int(decl["end"]),
		",".join(armor_levels(String(decl["vs"]))),
		int(decl["remaining"]), int(decl["max_hits"]),
		float(decl["multiplier"]), int(decl["delay"])]


# ==========================================
# 🌉 A PONTE PARA OS COMPONENTES
# ==========================================
func get_component(component_name: String) -> Component:
	if component_manager:
		return component_manager.get_component(component_name)
	return null
