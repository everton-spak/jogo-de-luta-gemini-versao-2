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

	if root_fsm:
		root_fsm.physics_update(delta)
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
# 🌉 A PONTE PARA OS COMPONENTES
# ==========================================
func get_component(component_name: String) -> Component:
	if component_manager:
		return component_manager.get_component(component_name)
	return null
