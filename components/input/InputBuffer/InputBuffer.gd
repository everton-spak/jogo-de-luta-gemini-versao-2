class_name InputBuffer
extends Component

# Prioridade de avaliacao dos moves declarada em dados (SunForce,
# 2026-12-22): quem e testado primeiro nao depende mais da ordem dos
# filhos na cena nem de excecoes forcadas no codigo.
const PriorityDataScript := preload("res://data/priority/TransitionPriorityData.gd")
const PRIORITY := preload("res://data/priority/transition_priority.tres")

# Referências aos sub-componentes
var history: InputHistoryComponent
var interpreter: DirectionalInterpreterComponent
var motions: MotionInterpreterComponent
var charge: ChargeTrackerComponent
var simultaneous: SimultaneousInterpreterComponent
var input: Component

# Última query detectada (para debug)
var last_query: Dictionary = {}

# Debounce direcional: evita registrar transições de 1 frame ao soltar diagonais
var _pending_dir: String = ""
var _pending_dir_start_ms: int = 0
var _last_added_dir: String = ""
# ~2 frames a 60fps; impede que o "F" de 1 frame ao soltar DF vire Hadoken acidental
const MIN_DIR_HOLD_MS: int = 20

func _on_initialized() -> void:
	history = get_component("InputHistoryComponent")
	interpreter = get_component("DirectionalInterpreterComponent")
	motions = get_component("MotionInterpreterComponent")
	charge = get_component("ChargeTrackerComponent")
	simultaneous = get_component("SimultaneousInterpreterComponent")
	input = get_component("InputComponent")

# IMPORTANTE: chamado EXPLICITAMENTE por Fighter._physics_process antes do FSM rodar.
# Não usamos _process (Godot) porque _process roda DEPOIS de _physics_process no mesmo
# frame — isso fazia consume_action falhar (buffer ainda não tinha o input quando o FSM
# tentava consumir). Capturar aqui garante: capture → check_special_moves → physics_update.
func capture(_delta: float) -> void:
	if not input or not history: return

	# 1. Captura Botões de Ação (Just Pressed e Just Released para Negative Edge)
	for action in motions.ACTION_BUTTONS:
		if input.is_action_just_pressed(action):
			history._add_to_buffer(action)
		if input.is_action_just_released(action):
			history._add_to_buffer(action + "_up")

	# 2. Captura Direcionais com debounce mínimo
	# Direcionais precisam ser segurados por MIN_DIR_HOLD_MS antes de entrar no buffer.
	# Isso evita que "F" de 1 frame (ao soltar DF liberando uma tecla por vez)
	# complete acidentalmente uma sequência de Hadoken.
	var dir_string = interpreter.get_direction_string()
	var now = SimClock.now_msec()

	if dir_string != _pending_dir:
		_pending_dir = dir_string
		_pending_dir_start_ms = now
	elif (now - _pending_dir_start_ms) >= MIN_DIR_HOLD_MS and dir_string != _last_added_dir:
		history._add_to_buffer(dir_string)
		_last_added_dir = dir_string

# --- SISTEMA DE BUSCA RECURSIVA ---

func check_special_moves(current_state_tags: Array[String] = []) -> Dictionary:
	if current_state_tags == null: return {}
	# Inicia a busca a partir de si mesmo
	var result = _evaluate_moves_recursively(self, current_state_tags)
	if not result.is_empty():
		last_query = result
	return result

func _evaluate_moves_recursively(node_to_search: Node, tags: Array[String]) -> Dictionary:
	# Ordem de avaliacao = prioridade declarada em
	# data/priority/transition_priority.tres (move_order), reproduzindo
	# a ordem efetiva anterior: ZonerFlashMove na frente (charge
	# Baixo -> Cima+chute vence o pulo, senao sempre viraria pulo; so
	# dispara com a carga pronta), JumpMove em seguida ("Instant Air
	# Attacks": Pulo + Soco no mesmo frame), depois os motions na
	# ordem declarada (623/ShoryukenMove antes de 236/HadoukenMove) e
	# o resto. Reordenar filhos na cena nao muda mais quem vence.
	var ordered_list = PriorityDataScript.ordered_nodes(
		node_to_search.get_children(), PRIORITY.move_order)

	for child in ordered_list:
		# Se for um golpe (MoveComponent ou herdeiro)
		if child is MoveComponent:
			if _check_tags(child, tags):
				var result = child.check_execution_query(self)
				if result and not result.is_empty():
					return {"query": result}
		# Se for uma pasta (Node simples ou organizador com filhos)
		elif child.get_child_count() > 0:
			var nested_result = _evaluate_moves_recursively(child, tags)
			if not nested_result.is_empty():
				return nested_result
				
	return {}

func _check_tags(move: MoveComponent, current_tags: Array[String]) -> bool:
	# Fase F: move exclusivo de personagem (ex.: charge so do Zoner,
	# motions so do Equilibrado).
	if move.required_character != "":
		var cid := String(fighter.get("character_id")) if fighter else ""
		if cid != move.required_character:
			return false
	if move.allowed_tags.is_empty(): return true
	for t in current_tags:
		if t in move.allowed_tags: return true
	return false
