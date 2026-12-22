class_name RollbackSession
extends RefCounted

# Nucleo de rollback online (determinismo etapa 5, ideia do
# DARKLINGS aprovada pelo Everton em 2026-12-21, online como
# meta), desacoplado do transporte: quem chama alimenta inputs
# locais/remotos e pacotes; o transporte UDP e a tela ficam no
# OnlineMatch. Modelo GGPO classico:
#
# - Input de um frame = bitmask de 8 bits (4 direcoes + 4
#   botoes). Just pressed/released derivam da diferenca pro frame
#   anterior, com a mesma semantica do teclado (direcoes tambem
#   entram nas listas do override, entao tap de esquiva e buffer
#   de super jump funcionam como no offline humano).
# - Input delay configuravel: o input amostrado no tick t vale
#   pro frame t+delay. Os primeiros `delay` frames sao neutros
#   dos dois lados por protocolo (confirmados de nascença).
# - Predicao do remoto: repetir o ultimo input remoto conhecido.
#   Quando o input real chega e difere do predito, restaura o
#   snapshot daquele frame (anel RollbackSnapshot, janela
#   limitada) e re-simula ate o frame atual.
# - Janela/stall: se o span nao confirmado atinge `window`
#   frames, a sessao para de avancar (nao inventa predicao alem
#   da janela nem descarta snapshot necessario). Input amostrado
#   durante o stall e descartado, como frame drop.
# - Hash por frame (StateHash) conferido entre pares: cada
#   pacote leva o hash do maior frame confirmado; divergencia em
#   frame confirmado emite desync_detected e trava a sessao com
#   erro reportado — nunca silencioso, nunca "corrige" sozinho.
# - Passo manual: em sessao, quem avanca a simulacao e esta
#   classe, nao a engine. step_frame() replica o tick de fisica
#   na mesma ordem: _tick_sequences e _begin_tick (antes no
#   sinal physics_frame), _physics_process dos nos da luta na
#   ordem (prioridade, arvore), flush de fim de frame
#   (StrikeResolver, KO pendente, deferreds registrados via
#   defer()). Os nos da luta tem o physics da engine desligado
#   durante a sessao pra nao andar duas vezes; camera/HUD/sprite
#   continuam na engine (cosmetico). Equivalencia passo manual x
#   tick da engine e provada em tests/test_rollback.gd com a
#   mesma sequencia de inputs e hash identico frame a frame.
# - SimClock virtual por frame da sessao (msec acumulado igual
#   ao harness), entao os dois pares veem o mesmo relogio.
#
# Limites honestos: sem criptografia/autenticacao (input/hash de
# quem manda o pacote sao aceitos; desync detecta divergencia,
# nao trapaça), sem lobby/matchmaking/NAT traversal (transporte
# e UDP direto IP:porta, ver OnlineMatch), espectadores nao
# existem. Balanceamento nao muda: offline nem passa por aqui.

const StateHashScript := preload("res://components/game/StateHash.gd")
const RollbackSnapshotScript := preload("res://components/game/RollbackSnapshot.gd")

signal desync_detected(frame: int, local_hash: String, remote_hash: String)
signal rollback_performed(from_frame: int, frames_resimulated: int)
signal session_error(message: String)

const BIT_LEFT := 1
const BIT_RIGHT := 2
const BIT_UP := 4
const BIT_DOWN := 8
const BIT_PUNCH_LIGHT := 16
const BIT_PUNCH_HEAVY := 32
const BIT_KICK_LIGHT := 64
const BIT_KICK_HEAVY := 128
const BUTTON_BITS := {
	"punch_light": BIT_PUNCH_LIGHT,
	"punch_heavy": BIT_PUNCH_HEAVY,
	"kick_light": BIT_KICK_LIGHT,
	"kick_heavy": BIT_KICK_HEAVY,
}
const DIR_BITS := {
	"left": BIT_LEFT, "right": BIT_RIGHT,
	"up": BIT_UP, "down": BIT_DOWN,
}
const FRAME_SEC := 1.0 / 60.0
const PACKET_MAGIC := "RLB1"
const PACKET_INPUT := 3
const PACKET_REDUNDANCY := 12

# Deferreds de gameplay durante o passo manual (ex.: invuln do
# throw, que offline entra via call_deferred no fim do frame).
# Estatico porque quem agenda (ThrowHurtBox) nao conhece a
# sessao; so existe uma sessao ativa por processo no jogo real.
# No teste de dois pares no mesmo processo os passos sao
# sequenciais e a fila e drenada no fim de cada step_frame.
static var manual_stepping: bool = false
static var _deferred_queue: Array = []

static func defer(callable: Callable) -> void:
	_deferred_queue.append(callable)

static func _flush_deferred() -> void:
	while not _deferred_queue.is_empty():
		var callable: Callable = _deferred_queue.pop_front()
		if callable.is_valid():
			callable.call()

var _mm: MatchManager = null
var _scene_root: Node = null
var _snapshot = null # RollbackSnapshot
var _step_nodes: Array = [] # nos com _physics_process, ordem do tick
var _sim_physics: Node = null
var _active: bool = false

var local_side: int = 1 # 1 = host/P1, 2 = guest/P2
var input_delay: int = 2
var window: int = 16

var current_frame: int = 0 # proximo frame a simular
var confirmed_frame: int = -1 # maior frame com os dois inputs reais
var desynced: bool = false
var error_message: String = ""

var _local_inputs: Dictionary = {} # frame -> mask (agendado)
var _remote_inputs: Dictionary = {} # frame -> mask (real, recebido)
var _used_local: Dictionary = {} # frame -> mask aplicado
var _used_remote: Dictionary = {} # frame -> mask aplicado (real ou predito)
var _snapshots: Dictionary = {} # frame -> snapshot antes do passo
var _hashes: Dictionary = {} # frame -> hash depois do passo
var _remote_hashes: Dictionary = {} # frame -> hash do par
var _msec: float = 0.0
var _remote_ack_cached: int = -1
var last_remote_ack: int = -1 # ack vindo do par (lag estimado)
var _tick_count: int = 0 # ticks de parede desde o inicio

# Estatisticas (medicao honesta pro relatorio/HUD).
var stat_rollbacks: int = 0
var stat_frames_resimulated: int = 0
var stat_max_rollback_depth: int = 0
var stat_stall_ticks: int = 0
var stat_predicted_frames: int = 0
var stat_mispredictions: int = 0
var stat_step_total_usec: int = 0
var stat_step_count: int = 0

# ============================================================
# Input: bitmask <-> override do InputComponent
# ============================================================

static func mask_from_direction_buttons(dir: Vector2, buttons: Array) -> int:
	var mask := 0
	if dir.x < -0.5:
		mask |= BIT_LEFT
	elif dir.x > 0.5:
		mask |= BIT_RIGHT
	if dir.y < -0.5:
		mask |= BIT_UP
	elif dir.y > 0.5:
		mask |= BIT_DOWN
	for btn in buttons:
		mask |= int(BUTTON_BITS.get(String(btn), 0))
	return mask

# Amostra o teclado/gamepad do jogador local (prefixo p1_ sempre:
# o guest usa os controles do P1 na maquina dele e vira P2 na
# simulacao).
static func sample_local_mask(prefix: String = "p1_") -> int:
	var mask := 0
	for nome in DIR_BITS:
		if Input.is_action_pressed(prefix + nome):
			mask |= int(DIR_BITS[nome])
	for nome in BUTTON_BITS:
		if Input.is_action_pressed(prefix + nome):
			mask |= int(BUTTON_BITS[nome])
	return mask

static func apply_mask(fighter: Fighter, mask: int, prev_mask: int) -> void:
	var inp = fighter.get_component("InputComponent") if fighter else null
	if not inp:
		return
	var dir := Vector2.ZERO
	if mask & BIT_LEFT:
		dir.x -= 1.0
	if mask & BIT_RIGHT:
		dir.x += 1.0
	if mask & BIT_UP:
		dir.y -= 1.0
	if mask & BIT_DOWN:
		dir.y += 1.0
	var just_pressed: Array = []
	var held: Array = []
	var just_released: Array = []
	for nome in DIR_BITS:
		_collect_bit(mask, prev_mask, int(DIR_BITS[nome]), nome,
			just_pressed, held, just_released)
	for nome in BUTTON_BITS:
		_collect_bit(mask, prev_mask, int(BUTTON_BITS[nome]), nome,
			just_pressed, held, just_released)
	inp.override_active = true
	inp.override_direction = dir
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = just_pressed
	inp.override_held_list = held
	inp.override_just_released_list = just_released

static func _collect_bit(mask: int, prev_mask: int, bit: int, nome: String,
		just_pressed: Array, held: Array, just_released: Array) -> void:
	if mask & bit:
		held.append(nome)
		if not (prev_mask & bit):
			just_pressed.append(nome)
	elif prev_mask & bit:
		just_released.append(nome)

# Reset do estado de input que vaza entre partidas (mesma lista
# do harness em tools/balance_sim.gd, duplicada aqui porque o
# jogo nao pode depender de tools/): os dois pares partem do
# mesmo estado antes do frame 0.
static func reset_fighter_input_state(fighter: Fighter) -> void:
	fighter.air_dash_used = false
	fighter.wall_cling_used = false
	var inp = fighter.get_component("InputComponent")
	if inp:
		inp.override_direction = Vector2.ZERO
		inp.override_just_pressed = ""
		inp.override_held = ""
		inp.override_just_pressed_list.clear()
		inp.override_held_list.clear()
		inp.override_just_released_list.clear()
	var dodge_move = fighter.find_child("DodgeMove", true, false)
	if dodge_move:
		dodge_move._last_dodge_start_ms = 0
		dodge_move._last_lr_tap_ms = 0
		dodge_move._last_lr_tap_x = 0.0
	var wall_splat = fighter.get_component("WallSplatComponent")
	if wall_splat:
		wall_splat._last_splat_ms = 0
	var jump_move = fighter.find_child("JumpMove", true, false)
	if jump_move:
		jump_move._down_buffer_frames = 0
	var guard_meter = fighter.get_component("GuardMeterComponent")
	if guard_meter:
		guard_meter._blocks_in_combo = 0
		guard_meter._last_block_ms = 0
		guard_meter._was_critical = false
	var stun_system = fighter.get_component("StunSystemComponent")
	if stun_system:
		stun_system._hits_in_combo = 0
		stun_system._last_hit_ms = 0
		stun_system._was_critical = false
	var cancel = fighter.get_component("CancelComponent")
	if cancel:
		cancel.reset_combo_state()
	var attack = fighter.get_component("AttackComponent")
	if attack:
		attack._frames = 0
		attack._launched = false
		attack._active_ended = false
		attack._recovered = false
	var buf = fighter.get_component("InputBufferComponent")
	if not buf:
		return
	if buf.history:
		buf.history._buffer.clear()
		buf.history.last_consumed_action = ""
		buf.history.last_consumed_time = 0
	if buf.charge:
		buf.charge._dir_charge_time = {"B": 0.0, "D": 0.0}
		buf.charge._dir_drop_time = {"B": 0, "D": 0}
		buf.charge._btn_charge_time.clear()
	buf._pending_dir = ""
	buf._pending_dir_start_ms = 0
	buf._last_added_dir = ""
	buf.last_query = {}

# ============================================================
# Ciclo de vida da sessao
# ============================================================

# Prepara a sessao sobre uma luta ja montada (personagens
# aplicados, start_new_match chamado, overrides limpos). Assume
# o passo manual: desliga o physics da engine nos nos da luta e
# desconecta os handlers do sinal physics_frame que o passo
# manual chama explicitamente.
func start(mm: MatchManager, side: int, delay: int = 2,
		rollback_window: int = 16) -> void:
	_mm = mm
	_scene_root = mm.get_parent()
	local_side = side
	input_delay = maxi(0, delay)
	window = maxi(1, rollback_window)
	current_frame = 0
	confirmed_frame = -1
	desynced = false
	error_message = ""
	_local_inputs.clear()
	_remote_inputs.clear()
	_used_local.clear()
	_used_remote.clear()
	_snapshots.clear()
	_hashes.clear()
	_remote_hashes.clear()
	_msec = 0.0
	_remote_ack_cached = -1
	_tick_count = 0
	stat_rollbacks = 0
	stat_frames_resimulated = 0
	stat_max_rollback_depth = 0
	stat_stall_ticks = 0
	stat_predicted_frames = 0
	stat_mispredictions = 0
	stat_step_total_usec = 0
	stat_step_count = 0
	# Frames de delay: neutros dos dois lados por protocolo.
	for f in input_delay:
		_local_inputs[f] = 0
		_remote_inputs[f] = 0
	_snapshot = RollbackSnapshotScript.new()
	_snapshot.build(mm)
	_sim_physics = _scene_root.get_node_or_null("SimPhysics") \
		if _scene_root else null
	_collect_step_nodes()
	_take_over_engine_step()
	SimClock.enable_virtual(0)
	_active = true
	_update_confirmed()

func stop() -> void:
	if not _active:
		return
	_active = false
	manual_stepping = false
	_deferred_queue.clear()
	# Devolve o passo pra engine.
	for node in _step_nodes:
		if is_instance_valid(node):
			node.set_physics_process(true)
	for proj in _projectiles():
		_set_subtree_physics(proj, true)
	var tree := _scene_root.get_tree() if _scene_root else null
	if tree:
		if not tree.physics_frame.is_connected(_mm._tick_sequences):
			tree.physics_frame.connect(_mm._tick_sequences)
		if _sim_physics and not tree.physics_frame.is_connected(
				_sim_physics._begin_tick):
			tree.physics_frame.connect(_sim_physics._begin_tick)
	SimClock.disable_virtual()

func is_active() -> bool:
	return _active

func _collect_step_nodes() -> void:
	_step_nodes.clear()
	var found: Array = []
	_collect_physics_nodes(_scene_root, found)
	# Ordem do tick da engine: prioridade de fisica, depois
	# ordem da arvore (a coleta ja e depth-first).
	var indexed: Array = []
	for i in found.size():
		indexed.append([found[i].process_physics_priority, i, found[i]])
	indexed.sort_custom(func(a, b):
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for item in indexed:
		_step_nodes.append(item[2])

func _collect_physics_nodes(node: Node, out: Array) -> void:
	if node == null:
		return
	if node.is_physics_processing() and not _is_cosmetic(node):
		out.append(node)
	for child in node.get_children():
		_collect_physics_nodes(child, out)

func _is_cosmetic(node: Node) -> bool:
	# Camera e overlay de debug leem a luta, nao decidem nada:
	# continuam na engine durante a sessao.
	return node is Camera2D or node.name == "DebugOverlay"

func _take_over_engine_step() -> void:
	for node in _step_nodes:
		node.set_physics_process(false)
	for proj in _projectiles():
		_set_subtree_physics(proj, false)
	var tree := _scene_root.get_tree() if _scene_root else null
	if tree:
		if tree.physics_frame.is_connected(_mm._tick_sequences):
			tree.physics_frame.disconnect(_mm._tick_sequences)
		if _sim_physics and tree.physics_frame.is_connected(
				_sim_physics._begin_tick):
			tree.physics_frame.disconnect(_sim_physics._begin_tick)

func _disable_projectile_physics() -> void:
	for proj in _projectiles():
		_set_subtree_physics(proj, false)

func _projectiles() -> Array:
	var out: Array = []
	if _scene_root:
		for child in _scene_root.get_children():
			if child is HadoukenProjectile:
				out.append(child)
	return out

func _set_subtree_physics(node: Node, enabled: bool) -> void:
	if node.has_method("_physics_process"):
		node.set_physics_process(enabled)
	for child in node.get_children():
		_set_subtree_physics(child, enabled)

# ============================================================
# Passo manual de um frame
# ============================================================

# Avanca a simulacao 1 frame com os masks dos dois lados.
# Replica o tick de fisica da engine (ver cabecalho). Nao captura
# snapshot nem hash: quem chama (advance/re-simulacao) faz.
func step_frame(p1_mask: int, p2_mask: int,
		prev_p1_mask: int, prev_p2_mask: int) -> void:
	var t0 := Time.get_ticks_usec()
	manual_stepping = true
	SimClock.enable_virtual(_msec)
	apply_mask(_mm.fighter_p1, p1_mask, prev_p1_mask)
	apply_mask(_mm.fighter_p2, p2_mask, prev_p2_mask)
	# Antes no sinal physics_frame, nesta ordem de conexao
	# (MatchManager pronto antes do SimPhysics na cena).
	_mm._tick_sequences()
	if _sim_physics:
		_sim_physics._begin_tick()
	# Projeteis vivos entram antes do SimPhysics (prioridade 0,
	# fim da arvore), como na engine.
	var nodes: Array = _step_nodes.duplicate()
	var sim_index := nodes.find(_sim_physics)
	for proj in _projectiles():
		var proj_nodes: Array = []
		_collect_physics_nodes(proj, proj_nodes)
		# _collect_physics_nodes usa is_physics_processing, que
		# desligamos nos projeteis: coleta manual abaixo.
		if proj_nodes.is_empty():
			_collect_manual_nodes(proj, proj_nodes)
		for pn in proj_nodes:
			if sim_index >= 0:
				nodes.insert(sim_index, pn)
				sim_index += 1
			else:
				nodes.append(pn)
	for node in nodes:
		if is_instance_valid(node):
			node._physics_process(FRAME_SEC)
	# Flush de fim de frame: o que offline roda deferred no idle.
	StrikeResolver.resolve_all()
	if _mm._ko_pending:
		_mm._resolve_ko_round_end()
	_flush_deferred()
	# Projeteis nascidos neste passo nao podem andar pela engine.
	_disable_projectile_physics()
	manual_stepping = false
	_msec += FRAME_SEC * 1000.0
	stat_step_total_usec += Time.get_ticks_usec() - t0
	stat_step_count += 1

func _collect_manual_nodes(node: Node, out: Array) -> void:
	if node.has_method("_physics_process") and not _is_cosmetic(node):
		out.append(node)
	for child in node.get_children():
		_collect_manual_nodes(child, out)

# ============================================================
# Avanco, predicao, rollback, confirmacao
# ============================================================

# Um tick de parede: agenda o input local amostrado pra
# current+delay e simula 1 frame, se a janela permitir.
# Retorna false em stall/desync (frame nao avancou).
func advance(local_mask: int) -> bool:
	if not _active or desynced:
		return false
	_tick_count += 1
	if current_frame - confirmed_frame > window:
		stat_stall_ticks += 1
		return false
	_local_inputs[current_frame + input_delay] = local_mask & 0xFF
	_simulate_current_frame()
	current_frame += 1
	_update_confirmed()
	_prune()
	return true

func _simulate_current_frame() -> void:
	var f := current_frame
	SimClock.enable_virtual(_msec)
	_snapshots[f] = _snapshot.capture()
	var local_mask := int(_local_inputs.get(f, 0))
	var remote_mask: int
	if _remote_inputs.has(f):
		remote_mask = int(_remote_inputs[f])
	else:
		remote_mask = _predicted_remote_mask(f)
		stat_predicted_frames += 1
	_used_local[f] = local_mask
	_used_remote[f] = remote_mask
	_step_with_masks(f, local_mask, remote_mask)
	_hashes[f] = StateHashScript.snapshot_hash(_mm)

func _predicted_remote_mask(frame: int) -> int:
	# Repetir o ultimo input remoto real conhecido.
	var f := frame - 1
	while f >= 0:
		if _remote_inputs.has(f):
			return int(_remote_inputs[f])
		f -= 1
	return 0

func _step_with_masks(frame: int, local_mask: int, remote_mask: int) -> void:
	var prev_local := int(_used_local.get(frame - 1, 0))
	var prev_remote := int(_used_remote.get(frame - 1, 0))
	if local_side == 1:
		step_frame(local_mask, remote_mask, prev_local, prev_remote)
	else:
		step_frame(remote_mask, local_mask, prev_remote, prev_local)

# Input remoto real chegou (direto ou via pacote). Se difere do
# predito num frame ja simulado, faz rollback e re-simula.
func receive_remote_input(frame: int, mask: int) -> void:
	if not _active or frame < 0:
		return
	mask &= 0xFF
	if _remote_inputs.has(frame):
		if int(_remote_inputs[frame]) != mask:
			_report_error("input remoto conflitante no frame %d" % frame)
		return
	_remote_inputs[frame] = mask
	while _remote_inputs.has(_remote_ack_cached + 1):
		_remote_ack_cached += 1
	if frame < current_frame and _used_remote.has(frame) \
			and int(_used_remote[frame]) != mask:
		stat_mispredictions += 1
		_rollback_to(frame)
	_update_confirmed()
	_check_remote_hashes()
	_prune()

func _rollback_to(frame: int) -> void:
	if not _snapshots.has(frame):
		_report_error("rollback pro frame %d sem snapshot (janela %d, atual %d)"
			% [frame, window, current_frame])
		return
	var depth := current_frame - frame
	stat_rollbacks += 1
	stat_frames_resimulated += depth
	stat_max_rollback_depth = maxi(stat_max_rollback_depth, depth)
	if not _snapshot.restore(_snapshots[frame]):
		_report_error("falha ao restaurar snapshot do frame %d" % frame)
		return
	_msec = float((_snapshots[frame]["clock"] as Dictionary)["msec"])
	_disable_projectile_physics()
	for f in range(frame, current_frame):
		SimClock.enable_virtual(_msec)
		_snapshots[f] = _snapshot.capture()
		var local_mask := int(_local_inputs.get(f, 0))
		var remote_mask: int
		if _remote_inputs.has(f):
			remote_mask = int(_remote_inputs[f])
		else:
			remote_mask = _predicted_remote_mask(f)
		_used_local[f] = local_mask
		_used_remote[f] = remote_mask
		_step_with_masks(f, local_mask, remote_mask)
		_hashes[f] = StateHashScript.snapshot_hash(_mm)
	rollback_performed.emit(frame, depth)

func _update_confirmed() -> void:
	while confirmed_frame + 1 < current_frame \
			and _remote_inputs.has(confirmed_frame + 1) \
			and _local_inputs.has(confirmed_frame + 1):
		confirmed_frame += 1

func _prune() -> void:
	# Snapshot/input so servem ate o frame confirmado; hash fica
	# mais tempo pra conferir o hash atrasado do par.
	var min_keep := confirmed_frame
	for f in _snapshots.keys():
		if int(f) < min_keep:
			_snapshots.erase(f)
	for f in _used_local.keys():
		if int(f) < min_keep - 1:
			_used_local.erase(f)
			_used_remote.erase(f)
	for f in _local_inputs.keys():
		if int(f) < min_keep - 1:
			_local_inputs.erase(f)
	for f in _remote_inputs.keys():
		if int(f) < min_keep - 1:
			_remote_inputs.erase(f)
	# Hashes ficam a sessao inteira: 16 chars por frame, e o hash
	# do par pode chegar atrasado pra conferir frame antigo.

# ============================================================
# Hash do par / desync
# ============================================================

func receive_remote_hash(frame: int, hash_value: String) -> void:
	if frame < 0 or hash_value == "":
		return
	_remote_hashes[frame] = hash_value
	_check_remote_hashes()

func _check_remote_hashes() -> void:
	if desynced:
		return
	for f in _remote_hashes.keys():
		var frame := int(f)
		if frame <= confirmed_frame and _hashes.has(frame):
			if String(_hashes[frame]) != String(_remote_hashes[frame]):
				desynced = true
				error_message = "desync no frame %d: local %s != remoto %s" % [
					frame, String(_hashes[frame]),
					String(_remote_hashes[frame])]
				desync_detected.emit(frame, String(_hashes[frame]),
					String(_remote_hashes[frame]))
				session_error.emit(error_message)
				return

func _report_error(message: String) -> void:
	if error_message == "":
		error_message = message
	desynced = true
	session_error.emit(message)

func hash_at(frame: int) -> String:
	return String(_hashes.get(frame, ""))

func snapshot_count() -> int:
	return _snapshots.size()

func stats() -> Dictionary:
	return {
		"current_frame": current_frame,
		"confirmed_frame": confirmed_frame,
		"rollbacks": stat_rollbacks,
		"frames_resimulated": stat_frames_resimulated,
		"max_rollback_depth": stat_max_rollback_depth,
		"stall_ticks": stat_stall_ticks,
		"predicted_frames": stat_predicted_frames,
		"mispredictions": stat_mispredictions,
		"avg_step_ms": stat_step_total_usec / 1000.0
			/ maxf(1.0, float(stat_step_count)),
		"avg_capture_ms": _snapshot.avg_capture_ms() if _snapshot else 0.0,
		"avg_restore_ms": _snapshot.avg_restore_ms() if _snapshot else 0.0,
		"snapshots_in_ring": _snapshots.size(),
		"desynced": desynced,
		"error": error_message,
	}

# ============================================================
# Pacote de inputs (transporte-agnostico: bytes)
# ============================================================
# Formato: magic "RLB1" + tipo u8 + ultimo_frame i32 + qtd u8 +
# masks[qtd] (frames ultimo-qtd+1..ultimo, redundancia contra
# perda UDP) + confirmado i32 + hash do confirmado (8 bytes) +
# ack i32 (maior frame remoto contiguo recebido).

func make_input_packet() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_data(PACKET_MAGIC.to_utf8_buffer())
	buf.put_u8(PACKET_INPUT)
	var latest := current_frame + input_delay - 1
	var count := 0
	var masks: Array = []
	var f := latest
	while f >= 0 and count < PACKET_REDUNDANCY \
			and _local_inputs.has(f):
		masks.push_front(int(_local_inputs[f]))
		count += 1
		f -= 1
	buf.put_32(latest if count > 0 else -1)
	buf.put_u8(count)
	for mask in masks:
		buf.put_u8(mask)
	buf.put_32(confirmed_frame)
	var hash_bytes := PackedByteArray()
	hash_bytes.resize(8)
	if confirmed_frame >= 0 and _hashes.has(confirmed_frame):
		var decoded := String(_hashes[confirmed_frame]).hex_decode()
		if decoded.size() == 8:
			hash_bytes = decoded
	buf.put_data(hash_bytes)
	buf.put_32(_remote_ack())
	return buf.data_array

func _remote_ack() -> int:
	return _remote_ack_cached

# Retorna true se o pacote era de inputs e foi aplicado.
func receive_packet(data: PackedByteArray) -> bool:
	if data.size() < 5:
		return false
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = data
	if buf.get_data(4)[1].get_string_from_utf8() != PACKET_MAGIC:
		return false
	if buf.get_u8() != PACKET_INPUT:
		return false
	var latest := buf.get_32()
	var count := buf.get_u8()
	if count > 64 or buf.get_available_bytes() < count + 4 + 8 + 4:
		return false
	var first := latest - count + 1
	for i in count:
		var mask := buf.get_u8()
		if first + i >= 0:
			receive_remote_input(first + i, mask)
	var remote_confirmed := buf.get_32()
	var hash_bytes: PackedByteArray = buf.get_data(8)[1]
	# Hash zerado = par ainda sem frame confirmado.
	if remote_confirmed >= 0 and hash_bytes != PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]):
		receive_remote_hash(remote_confirmed, hash_bytes.hex_encode())
	last_remote_ack = buf.get_32()
	return true
