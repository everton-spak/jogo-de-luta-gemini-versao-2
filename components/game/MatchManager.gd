class_name MatchManager
extends Node

# Preload explicito: classe nova nao entra no cache global ate reimportar.
const FrameDataScript := preload("res://components/ui/FrameData.gd")
const KeyBindingsScript := preload("res://components/input/KeyBindings.gd")
const InputPromptsScript := preload("res://components/input/InputPrompts.gd")
const BoxAuthoringScript := preload("res://components/ui/BoxAuthoring.gd")
const OnlineMatchScript := preload("res://components/game/OnlineMatch.gd")
const RollbackSessionScript := preload("res://components/game/RollbackSession.gd")

signal phase_changed(new_phase: String)
signal round_started(round_number: int)
signal banner_requested(text: String, subtext: String, color: Color, duration: float)
signal timer_changed(seconds_left: int, training_mode: bool)
signal wins_changed(p1_wins: int, p2_wins: int)
signal training_mode_changed(enabled: bool)
signal combo_trials_changed(checklist_text: String, visible: bool)
signal frame_data_changed(snapshot: Dictionary, visible: bool)
signal key_bindings_changed(panel_text: String, visible: bool)
signal box_authoring_changed(panel_text: String, visible: bool)
# Prompts dinamicos (DARKLINGS): ultimo dispositivo usado ou binding
# remapeado mudou; HUD redesenha ajuda/rodape com os prompts novos.
signal prompts_changed(device: String)

enum Phase {
	SELECT,
	INTRO,
	FIGHTING,
	ROUND_OVER,
	MATCH_OVER,
}

@export var fighter_p1: Fighter
@export var fighter_p2: Fighter
@export var round_time_sec: int = 99
@export var rounds_to_win: int = 2
@export var p1_spawn_pos: Vector2 = Vector2(550.0, 920.0)
@export var p2_spawn_pos: Vector2 = Vector2(1370.0, 920.0)

var phase: Phase = Phase.SELECT
var current_round: int = 1
var p1_wins: int = 0
var p2_wins: int = 0
var training_mode: bool = false
# Online 1v1 (etapa 5): durante a partida online as teclas de
# treino/IA/selecao ficam bloqueadas (mudariam a simulacao de um
# lado so); so Esc sai. Quem dirige e o OnlineMatch.
var online_active: bool = false
var _online = null

# Fase F: selecao de personagem (menu titulo simples no banner).
# P1 escolhe com A/D ou setas e confirma com Enter; o oponente fica com
# o outro personagem. F8 reabre a selecao. Dados em data/characters/.
const CHARACTER_PATHS := [
	"res://data/characters/balanced.tres",
	"res://data/characters/zoner.tres",
]
var _characters: Array = []
var p1_character_index: int = 0
var ai_level: int = 1 # 0 Facil, 1 Normal, 2 Dificil (F7 alterna)

# Fase E: dummy de treino (F2 alterna parado/bloqueando/desligado),
# reset de posição (F3) e IA no oponente (F4).
var dummy_mode: int = 0 # 0=desligado, 1=parado, 2=bloqueando
var ai_enabled: bool = false

# Gravacao/reproducao de inputs do dummy (F5 grava controlando o oponente,
# F6 reproduz em loop). Cada frame: {dir, pressed, held, released}.
const DUMMY_BUTTONS := ["punch_light", "punch_heavy", "kick_light", "kick_heavy"]
var dummy_recording: bool = false
var dummy_playing: bool = false
var dummy_record_frames: Array = []
var dummy_play_index: int = 0
var _ai: AIInputComponent = null

# Combo Trials guiados no treino (F9 liga/desliga, F10 pula pro proximo).
# Sequencias por personagem em data/trials/*.tres (ComboTrialData); cada
# golpe que conecta (hit-confirm do CancelComponent do P1) marca o passo.
const TRIAL_PATHS := [
	"res://data/trials/balanced_1.tres",
	"res://data/trials/balanced_2.tres",
	"res://data/trials/balanced_3.tres",
	"res://data/trials/zoner_1.tres",
	"res://data/trials/zoner_2.tres",
	"res://data/trials/zoner_3.tres",
]
var trials_enabled: bool = false

# Frame meter + painel de frame data no treino (F11 liga/desliga, ideia do
# SF3comp). Le o golpe atual do P1 (dados do .tres via estado) e mede a
# vantagem on hit/on block na pratica: frame em que o defensor volta a
# agir menos frame em que o atacante volta a agir (ver FrameData.gd).
var frame_data_enabled: bool = false
var _fd_tick: int = 0
var _fd_current: Dictionary = {}
var _fd_last: Dictionary = {}
var _fd_pending: Dictionary = {}
var _fd_advantage_hit = null
var _fd_advantage_block = null
var _fd_advantage_source: String = ""
var _fd_note: String = ""
# Rebinding de controles do P1 (F12 na selecao, ideia do Castagne).
# Painel lista as acoes p1_*; setas navegam, Enter captura a proxima
# tecla/botao de gamepad, R restaura o padrao, Esc/F12 fecha. Conflito
# troca os bindings. Salva em user://key_bindings.cfg ao mudar.
var bindings_open: bool = false
var bindings_cursor: int = 0
var bindings_capturing: bool = false
var bindings_message: String = ""
# Ultimo dispositivo usado (teclado/controle) pros prompts dinamicos.
var prompt_device: String = "key"

# Autoria visual de hitbox/hurtbox no treino (B liga/desliga, ideia do
# Fxll3n/FightEngine). Congela o jogo, mostra as caixas sobre o sprite do
# P1 e ajusta o rascunho com teclas; so grava no .tres ao apertar Enter.
# Esc/B cancela sem gravar. Hurtbox e por postura: mostrada, nao editada.
var box_authoring_enabled: bool = false
var _box_states: Array = []
var _box_index: int = 0
var _box_frame: int = 0
var _box_variant: String = "close"
var _box_draft_offset := Vector2.ZERO
var _box_draft_size := Vector2.ZERO
var _box_dirty: bool = false
var _box_message: String = ""
var _box_overlay: Node2D = null

var trial_index: int = 0
var trial_step: int = 0
var _trials: Array = [] # ComboTrialData do personagem atual do P1
var _trial_elapsed: float = 0.0

var _timer_accum: float = 99.0
var _last_displayed_sec: int = 99
var _sequence_token: int = 0
# Sequencias temporizadas (intro, pausa do K.O., revive do treino)
# como contadores explicitos (determinismo etapa 3): antes eram
# corrotinas com await, cujo estado nao da pra fotografar num
# snapshot. Cada entrada: {kind, frames_left, token, ...dados}.
# _tick_sequences roda no sinal physics_frame, o ponto em que a
# corrotina antiga retomava do await. Bump no
# _sequence_token cancela as pendentes, como antes.
var _pending_sequences: Array = []
var _ticking_sequences: bool = false
var _ko_pending: bool = false
var _p1_regen_cooldown: float = 0.0
var _p2_regen_cooldown: float = 0.0
var _p1_last_hp: int = 1000
var _p2_last_hp: int = 1000

# Hot-reload dos .tres de move data no treino: guarda o hash do conteudo de
# cada arquivo usado e, ao detectar mudanca (salvar no editor), recarrega o
# recurso ignorando o cache e reaplica os numeros nos estados dos lutadores.
var _move_data_hashes: Dictionary = {}
var _hot_reload_accum: float = 0.0

func _ready() -> void:
	# Sequencias tickam no sinal physics_frame: e o ponto em que a
	# corrotina antiga retomava do await (antes do _physics_process
	# dos lutadores naquele tick). Tickar no fim do _physics_process
	# do MatchManager atrasava o reset do round em relacao aos
	# lutadores e divergiu uma partida do mirror do Zoner.
	get_tree().physics_frame.connect(_tick_sequences)
	KeyBindingsScript.load_bindings()
	_resolve_fighters()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_connect_fighter_signals()
	_box_overlay = BoxAuthoringScript.new()
	_box_overlay.z_index = 90
	get_parent().add_child.call_deferred(_box_overlay)
	_online = OnlineMatchScript.new()
	_online.name = "OnlineMatch"
	_online.setup(self)
	get_parent().add_child.call_deferred(_online)
	_load_characters()
	_apply_selected_characters()
	_enter_select()

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _resolve_fighters() -> void:
	var root := get_parent()
	if not root:
		return
	if not fighter_p1:
		fighter_p1 = root.get_node_or_null("Player1") as Fighter
	if not fighter_p2:
		fighter_p2 = root.get_node_or_null("Opponent") as Fighter
	if fighter_p1 and fighter_p2:
		if fighter_p1.target_fighter == null:
			fighter_p1.target_fighter = fighter_p2
		if fighter_p2.target_fighter == null:
			fighter_p2.target_fighter = fighter_p1

func _connect_fighter_signals() -> void:
	var h1 := _get_health(fighter_p1)
	if h1 and not h1.died.is_connected(_on_fighter_died):
		h1.died.connect(_on_fighter_died.bind(fighter_p1))
	var h2 := _get_health(fighter_p2)
	if h2 and not h2.died.is_connected(_on_fighter_died):
		h2.died.connect(_on_fighter_died.bind(fighter_p2))
	# Strike no P2 alimenta a medicao de vantagem do frame data (F11).
	var hurt2 = fighter_p2.get_component("HurtboxComponent") if fighter_p2 else null
	if hurt2 and hurt2.has_signal("strike_received") \
			and not hurt2.strike_received.is_connected(on_frame_data_strike):
		hurt2.strike_received.connect(on_frame_data_strike)
	# Hit-confirm do P1 alimenta os Combo Trials (F9).
	var cancel1 = fighter_p1.get_component("CancelComponent") if fighter_p1 else null
	if cancel1 and cancel1.has_signal("hit_confirmed") \
			and not cancel1.hit_confirmed.is_connected(on_trial_hit):
		cancel1.hit_confirmed.connect(on_trial_hit)

# Prompts dinamicos: registra o dispositivo do evento e, se mudou,
# redesenha as superficies visiveis (banner de selecao, painel F12,
# checklist de trials) e avisa o HUD. So exibicao.
func note_prompt_event(event: InputEvent) -> bool:
	if not InputPromptsScript.note_event(event):
		return false
	prompt_device = InputPromptsScript.last_device()
	prompts_changed.emit(prompt_device)
	if bindings_open:
		_emit_bindings_panel()
	elif phase == Phase.SELECT:
		_show_select_banner()
	if trials_enabled:
		_emit_trial_checklist()
	return true


func _notify_prompts_changed() -> void:
	prompt_device = InputPromptsScript.last_device()
	prompts_changed.emit(prompt_device)
	if trials_enabled:
		_emit_trial_checklist()


# Selecao navega pelo binding real de esquerda/direita (prompt da
# tela) e tambem pelo legado A/D e setas.
func _is_select_left(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if event.is_action_pressed("p1_left"):
		return true
	return event is InputEventKey and event.pressed \
		and (event as InputEventKey).physical_keycode in [KEY_A, KEY_LEFT]


func _is_select_right(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if event.is_action_pressed("p1_right"):
		return true
	return event is InputEventKey and event.pressed \
		and (event as InputEventKey).physical_keycode in [KEY_D, KEY_RIGHT]


func _unhandled_input(event: InputEvent) -> void:
	note_prompt_event(event)
	# Painel de rebinding aberto: captura tudo (tecla ou botao de gamepad).
	if bindings_open:
		_handle_bindings_input(event)
		return
	if box_authoring_enabled and event is InputEventKey and event.pressed and not event.echo:
		_handle_box_authoring_input(event as InputEventKey)
		return
	# Selecao pelo binding remapeado (inclusive botao de controle).
	if phase == Phase.SELECT and not online_active:
		if _is_select_left(event):
			select_character(p1_character_index - 1)
			return
		if _is_select_right(event):
			select_character(p1_character_index + 1)
			return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	if online_active:
		if key == KEY_ESCAPE and _online:
			_online.disconnect_match("voce saiu da partida online")
		return
	if _online and _online.is_busy():
		if key == KEY_ESCAPE:
			_online.disconnect_match("online cancelado")
			_show_select_banner()
			return
		return
	if phase == Phase.SELECT and key == KEY_H and _online:
		_online.host_from_config()
		return
	if phase == Phase.SELECT and key == KEY_J and _online:
		_online.join_from_config()
		return
	if phase == Phase.SELECT and key == KEY_F12:
		set_bindings_open(true)
	if phase == Phase.SELECT and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		confirm_selection()
	elif key == KEY_F8 and not training_mode:
		_sequence_token += 1
		Engine.time_scale = 1.0
		_reset_fighters_for_round()
		_enter_select()
	elif key == KEY_F7:
		ai_level = (ai_level + 1) % 3
		if _ai == null:
			_ai = AIInputComponent.new()
		var nome := _ai.apply_level(ai_level)
		banner_requested.emit("IA: " + nome, "F7 alterna dificuldade | F4 liga/desliga IA", Color(0.35, 0.9, 1.0), 1.0)
	elif key == KEY_R and phase != Phase.SELECT:
		start_new_match()
	elif (key == KEY_ENTER or key == KEY_KP_ENTER) and phase == Phase.MATCH_OVER:
		start_new_match()
	elif key == KEY_F1:
		set_training_mode(not training_mode)
	elif key == KEY_F2 and training_mode:
		dummy_mode = (dummy_mode + 1) % 3
		var nomes := ["DESLIGADO", "PARADO", "BLOQUEANDO"]
		banner_requested.emit("DUMMY: " + nomes[dummy_mode], "F2 alterna | F3 reseta posicao", Color(0.35, 0.9, 1.0), 1.0)
		_apply_dummy_override()
	elif key == KEY_F3 and training_mode:
		reset_positions()
	elif key == KEY_F5 and training_mode:
		if dummy_recording:
			stop_dummy_recording()
		else:
			start_dummy_recording()
	elif key == KEY_F6 and training_mode:
		if dummy_playing:
			stop_dummy_playback()
		else:
			start_dummy_playback()
	elif key == KEY_F9 and training_mode:
		set_combo_trials(not trials_enabled)
	elif key == KEY_F10 and training_mode and trials_enabled:
		advance_trial(false)
	elif key == KEY_F11 and training_mode:
		set_frame_data_enabled(not frame_data_enabled)
	elif key == KEY_B and training_mode:
		set_box_authoring_enabled(not box_authoring_enabled)
	elif key == KEY_F4:
		ai_enabled = not ai_enabled
		banner_requested.emit("IA: " + ("LIGADA" if ai_enabled else "DESLIGADA"), "F4 alterna", Color(0.35, 0.9, 1.0), 1.0)
		if not ai_enabled:
			_clear_opponent_override()

# --- Rebinding de controles do P1 (F12 na selecao) ---

func set_bindings_open(open: bool) -> void:
	bindings_open = open and phase == Phase.SELECT
	bindings_capturing = false
	if bindings_open:
		bindings_message = ""
	_emit_bindings_panel()
	_notify_prompts_changed()
	if not bindings_open and phase == Phase.SELECT:
		_show_select_banner()

func _emit_bindings_panel() -> void:
	key_bindings_changed.emit(bindings_panel_text(), bindings_open)

func bindings_panel_text() -> String:
	var linhas: Array[String] = ["REMAPEAR CONTROLES (P1)", "Ultimo dispositivo: %s" % InputPromptsScript.device_label(prompt_device), ""]
	var actions: Array = KeyBindingsScript.ACTIONS
	for i in actions.size():
		var action: String = actions[i]
		var cursor := "> " if i == bindings_cursor else "  "
		var valor := KeyBindingsScript.binding_name(
			KeyBindingsScript.current_binding(action))
		if bindings_capturing and i == bindings_cursor:
			valor = "aperte uma tecla ou botao..."
		linhas.append("%s%s: %s" % [cursor,
			String(KeyBindingsScript.LABELS[action]), valor])
	linhas.append("")
	if bindings_message != "":
		linhas.append(bindings_message)
	linhas.append("Setas navegam | Enter remapeia | R padrao | Esc fecha")
	return "\n".join(linhas)

func _handle_bindings_input(event: InputEvent) -> void:
	var actions: Array = KeyBindingsScript.ACTIONS
	if bindings_capturing:
		if event is InputEventKey and event.pressed and not event.echo:
			var code := (event as InputEventKey).physical_keycode
			if code == KEY_ESCAPE:
				bindings_capturing = false
				bindings_message = "Cancelado."
				_emit_bindings_panel()
			else:
				_apply_capture({"type": "key", "code": int(code)})
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed:
			_apply_capture({"type": "joy",
				"code": int((event as InputEventJoypadButton).button_index)})
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	match key:
		KEY_UP:
			bindings_cursor = wrapi(bindings_cursor - 1, 0, actions.size())
		KEY_DOWN:
			bindings_cursor = wrapi(bindings_cursor + 1, 0, actions.size())
		KEY_ENTER, KEY_KP_ENTER:
			bindings_capturing = true
			bindings_message = ""
		KEY_R:
			KeyBindingsScript.restore_defaults()
			KeyBindingsScript.save_bindings()
			bindings_message = "Padrao restaurado e salvo."
			_notify_prompts_changed()
		KEY_ESCAPE, KEY_F12:
			set_bindings_open(false)
			get_viewport().set_input_as_handled()
			return
		_:
			return
	_emit_bindings_panel()
	get_viewport().set_input_as_handled()

func _apply_capture(binding: Dictionary) -> void:
	var action: String = KeyBindingsScript.ACTIONS[bindings_cursor]
	var resultado: Dictionary = KeyBindingsScript.rebind(action, binding)
	bindings_capturing = false
	if not bool(resultado.get("ok", false)):
		bindings_message = "Tecla reservada do sistema, escolha outra."
	else:
		KeyBindingsScript.save_bindings()
		var swapped := String(resultado.get("swapped_with", ""))
		if swapped != "":
			bindings_message = "Trocado com %s e salvo." % String(
				KeyBindingsScript.LABELS[swapped])
		else:
			bindings_message = "Salvo."
	_emit_bindings_panel()

# --- Fase F: selecao de personagem / menu titulo ---

func _load_characters() -> void:
	_characters.clear()
	for path in CHARACTER_PATHS:
		var data := load(path) as CharacterData
		if data:
			_characters.append(data)

func p2_character_index() -> int:
	return 1 - p1_character_index if _characters.size() > 1 else 0

func _apply_selected_characters() -> void:
	if _characters.is_empty():
		return
	if fighter_p1:
		fighter_p1.apply_character(_characters[p1_character_index])
	if fighter_p2:
		fighter_p2.apply_character(_characters[p2_character_index()])
	if _ai:
		_ai.apply_personality(fighter_p2.character_data if fighter_p2 else null)

func _enter_select() -> void:
	phase = Phase.SELECT
	phase_changed.emit("SELECT")
	_freeze_fighter(fighter_p1)
	_freeze_fighter(fighter_p2)
	_show_select_banner()

func _freeze_fighter(f: Fighter) -> void:
	var inp = f.get_component("InputComponent") if f else null
	if inp:
		inp.override_active = true
		inp.override_direction = Vector2.ZERO
		inp.override_just_pressed = ""

func _show_select_banner() -> void:
	if _characters.is_empty():
		return
	var p1_nome: String = _characters[p1_character_index].display_name
	var p2_nome: String = _characters[p2_character_index()].display_name
	# Esquerda/direita sao os prompts do binding real; ENTER, H/J
	# (online) e F1/F12 sao teclas fixas de menu, nao remapeaveis.
	banner_requested.emit("JOGO DE LUTA",
		"P1: %s  vs  %s  |  %s/%s escolhe, ENTER luta, H host online, J entrar online, F1 treino, F12 controles" % [
			p1_nome, p2_nome,
			InputPromptsScript.prompt_for("p1_left", prompt_device),
			InputPromptsScript.prompt_for("p1_right", prompt_device)],
		Color(1.0, 0.85, 0.25), 999.0)

func select_character(index: int) -> void:
	if _characters.is_empty():
		return
	p1_character_index = wrapi(index, 0, _characters.size())
	_apply_selected_characters()
	if phase == Phase.SELECT:
		_show_select_banner()

func confirm_selection() -> void:
	_clear_fighter_override(fighter_p1)
	_clear_opponent_override()
	start_new_match()

func set_training_mode(enabled: bool) -> void:
	training_mode = enabled
	training_mode_changed.emit(training_mode)
	timer_changed.emit(_last_displayed_sec, training_mode)
	if training_mode:
		_snapshot_move_data_hashes()
		banner_requested.emit("MODO TREINO", "Vida Regenera | Tempo Infinito | F11 frame data (F1 pra sair)", Color(0.35, 0.9, 1.0), 1.4)
		_heal_and_revive(fighter_p1)
		_heal_and_revive(fighter_p2)
		if phase == Phase.SELECT:
			_clear_fighter_override(fighter_p1)
			_clear_opponent_override()
		if phase == Phase.MATCH_OVER or phase == Phase.ROUND_OVER or phase == Phase.SELECT:
			_sequence_token += 1
			Engine.time_scale = 1.0
			phase = Phase.FIGHTING
			phase_changed.emit("FIGHTING")
	else:
		if box_authoring_enabled:
			set_box_authoring_enabled(false)
		frame_data_enabled = false
		_fd_pending.clear()
		frame_data_changed.emit(frame_data_snapshot(), false)
		trials_enabled = false
		trial_step = 0
		combo_trials_changed.emit("", false)
		dummy_mode = 0
		dummy_recording = false
		dummy_playing = false
		dummy_record_frames.clear()
		dummy_play_index = 0
		_clear_fighter_override(fighter_p1)
		_clear_opponent_override()
		start_new_match()

# Partida online (etapa 5): personagens explicitos dos dois
# lados (host = P1, guest = P2; nao e "o outro" da selecao),
# treino/IA desligados e estado de input resetado igual nos dois
# pares antes do frame 0 da sessao de rollback.
func start_online_match(host_char: int, guest_char: int) -> void:
	if _characters.is_empty():
		_load_characters()
	training_mode = false
	training_mode_changed.emit(false)
	ai_enabled = false
	dummy_mode = 0
	dummy_recording = false
	dummy_playing = false
	trials_enabled = false
	frame_data_enabled = false
	if box_authoring_enabled:
		set_box_authoring_enabled(false)
	online_active = true
	p1_character_index = clampi(host_char, 0, _characters.size() - 1)
	var guest_index := clampi(guest_char, 0, _characters.size() - 1)
	fighter_p1.apply_character(_characters[p1_character_index])
	fighter_p2.apply_character(_characters[guest_index])
	start_new_match()
	fighter_p1.apply_character(_characters[p1_character_index])
	fighter_p2.apply_character(_characters[guest_index])
	RollbackSessionScript.reset_fighter_input_state(fighter_p1)
	RollbackSessionScript.reset_fighter_input_state(fighter_p2)

func end_online_match() -> void:
	if not online_active and phase != Phase.SELECT:
		# Cancelamento de espera/conexao: so volta o banner.
		if phase == Phase.SELECT:
			_show_select_banner()
		return
	online_active = false
	Engine.time_scale = 1.0
	_sequence_token += 1
	_ko_pending = false
	_clear_fighter_override(fighter_p1)
	_clear_opponent_override()
	_reset_fighters_for_round()
	_enter_select()

func start_new_match() -> void:
	_sequence_token += 1
	_ko_pending = false
	Engine.time_scale = 1.0
	p1_wins = 0
	p2_wins = 0
	current_round = 1
	_reset_super_meter(fighter_p1)
	_reset_super_meter(fighter_p2)
	# Golpe condicional: usos sao por partida, zeram aqui;
	# entre rounds persistem (reset de round so limpa a
	# sequencia de whiffs, ver _reset_single_fighter).
	if fighter_p1 and fighter_p1.has_method("reset_conditional_match"):
		fighter_p1.reset_conditional_match()
	if fighter_p2 and fighter_p2.has_method("reset_conditional_match"):
		fighter_p2.reset_conditional_match()
	_begin_round()

func _begin_round() -> void:
	_sequence_token += 1
	_ko_pending = false
	Engine.time_scale = 1.0

	_reset_fighters_for_round()

	_timer_accum = float(round_time_sec)
	_last_displayed_sec = round_time_sec
	phase = Phase.INTRO
	phase_changed.emit("INTRO")
	round_started.emit(current_round)
	wins_changed.emit(p1_wins, p2_wins)
	timer_changed.emit(_last_displayed_sec, training_mode)

	if training_mode:
		_snapshot_move_data_hashes()
		banner_requested.emit("MODO TREINO", "PRATIQUE LIVREMENTE", Color(0.35, 0.9, 1.0), 1.0)
		phase = Phase.FIGHTING
		phase_changed.emit("FIGHTING")
		return

	banner_requested.emit("ROUND %d" % current_round, "GET READY!", Color(1.0, 0.85, 0.25), 0.7)
	# chained: intro agendada de dentro do _tick_sequences (round_over
	# vencido no sinal). Ver _schedule_sequence/_finish_intro.
	_schedule_sequence("intro", 42, {"chained": _ticking_sequences})

func _finish_intro(seq: Dictionary = {}) -> void:
	banner_requested.emit("FIGHT!", "", Color(1.0, 0.35, 0.2), 0.55)
	phase = Phase.FIGHTING
	phase_changed.emit("FIGHTING")
	if bool(seq.get("chained", false)):
		# Intro encadeada: na corrotina antiga o timer ja tinha
		# decrementado 1 tick quando a fase FIGHTING era lida;
		# consome esse tick aqui pra nao atrasar o timer do round.
		_timer_accum = maxf(0.0, _timer_accum - get_physics_process_delta_time())
		var sec: int = ceili(_timer_accum)
		if sec != _last_displayed_sec:
			_last_displayed_sec = sec
			timer_changed.emit(_last_displayed_sec, false)

# Agenda uma sequencia contada em frames de fisica (etapa 1: sem
# timer de parede; etapa 3: contador explicito, capturavel no
# snapshot). frames = espera da corrotina antiga (N sinais
# physics_frame). O contador decrementa no sinal, antes do
# _physics_process dos lutadores, como o resume do await.
# Equivalencia medida: partida seed 12345 (8.939 frames, mesmo
# vencedor/HP) e mirror do Zoner seed 312657 identicos ao codigo
# antigo, exceto o hash lido no tick em que o novo round comeca
# (ja mostra a intro; a corrotina comecava o round depois da
# leitura daquele tick) -- 2 registros por partida de 3 rounds.
func _schedule_sequence(kind: String, frames: int, data: Dictionary = {}) -> void:
	var decrements := frames
	if kind == "intro" and bool(data.get("chained", false)):
		# Agendada no sinal em que o round_over venceu: a corrotina
		# antiga so recebia os sinais seguintes, mas o contador ja
		# esta conectado -- +1 pra cair no mesmo tick.
		decrements = frames + 1
	var seq := {
		"kind": kind,
		"frames_left": decrements,
		"token": _sequence_token,
	}
	for key in data:
		seq[key] = data[key]
	_pending_sequences.append(seq)

# Avanca as sequencias pendentes 1 tick, no sinal physics_frame:
# mesmo ponto em que a corrotina antiga retomava do await.
func _tick_sequences() -> void:
	if _pending_sequences.is_empty():
		return
	var restantes: Array = []
	var vencidas: Array = []
	for seq in _pending_sequences:
		if int(seq.get("token", -1)) != _sequence_token:
			continue # cancelada por bump de token (F8, novo round...)
		seq["frames_left"] = int(seq["frames_left"]) - 1
		if int(seq["frames_left"]) <= 0:
			vencidas.append(seq)
		else:
			restantes.append(seq)
	_pending_sequences = restantes
	_ticking_sequences = true
	for seq in vencidas:
		# Uma vencida pode bumpar o token (ex.: round_over -> novo
		# round) e cancelar as demais vencidas do mesmo tick.
		if int(seq.get("token", -1)) != _sequence_token:
			continue
		match String(seq.get("kind", "")):
			"intro":
				_finish_intro(seq)
			"round_over":
				_advance_round_over(seq)
			"revive":
				if training_mode:
					_heal_and_revive(fighter_p1 if String(seq.get("fighter", "")) == "p1" else fighter_p2)
	_ticking_sequences = false

func _physics_process(delta: float) -> void:
	if training_mode:
		_tick_frame_data()
	if training_mode and dummy_recording:
		record_dummy_frame(_capture_p1_frame())
	elif training_mode and dummy_playing:
		playback_dummy_tick()
	elif training_mode and dummy_mode != 0:
		_apply_dummy_override()
	elif ai_enabled and phase == Phase.FIGHTING:
		_tick_ai()
	_tick_match(delta)

func _opponent_input() -> Component:
	return fighter_p2.get_component("InputComponent") if fighter_p2 else null

func _clear_opponent_override() -> void:
	_clear_fighter_override(fighter_p2)

func _clear_fighter_override(f: Fighter) -> void:
	var inp = f.get_component("InputComponent") if f else null
	if inp:
		inp.override_active = false
		inp.override_direction = Vector2.ZERO
		inp.override_just_pressed = ""
		inp.override_held = ""
		inp.override_just_pressed_list.clear()
		inp.override_held_list.clear()
		inp.override_just_released_list.clear()

func _apply_dummy_override() -> void:
	var inp := _opponent_input()
	if not inp:
		return
	if dummy_mode == 0:
		_clear_opponent_override()
		return
	inp.override_active = true
	inp.override_just_pressed = ""
	if dummy_mode == 1:
		inp.override_direction = Vector2.ZERO
	else:
		# Bloqueando: segura pra longe do Player1.
		var away := signf(fighter_p2.global_position.x - fighter_p1.global_position.x)
		inp.override_direction = Vector2(away if away != 0.0 else 1.0, 0)

func reset_positions() -> void:
	_reset_single_fighter(fighter_p1, p1_spawn_pos, 1.0)
	_reset_single_fighter(fighter_p2, p2_spawn_pos, -1.0)
	_apply_dummy_override()

func _tick_ai() -> void:
	var inp := _opponent_input()
	if not inp or not fighter_p1 or not fighter_p2:
		return
	if _ai == null:
		_ai = AIInputComponent.new()
		_ai.apply_level(ai_level)
	_ai.apply_personality(fighter_p2.character_data)
	var dist := absf(fighter_p2.global_position.x - fighter_p1.global_position.x)
	var facing := signf(fighter_p1.global_position.x - fighter_p2.global_position.x)
	var attacking := false
	var fsm = fighter_p1.get("root_fsm")
	if fsm:
		attacking = "Attacking" in fsm.get_tags()
	var proj_dist := AIInputComponent.incoming_projectile_distance(fighter_p2)
	var d := _ai.tick(dist, facing if facing != 0.0 else -1.0, attacking, proj_dist,
		AIInputComponent.is_neutral_ground(fighter_p2),
		AIInputComponent.context_for(fighter_p2, fighter_p1))
	inp.override_active = true
	inp.override_direction = d["direction"]
	# Dois botões no mesmo frame (dash LP+LK da IA); sobrescreve a
	# lista a cada frame pra não sobrar botão velho no override.
	inp.override_just_pressed_list = (d.get("actions", []) as Array).duplicate()
	if d["action"] != "":
		inp.override_just_pressed = d["action"]

# Timer do round, regen/hot-reload/trials do treino: tudo no tick
# de fisica (determinismo etapa 1), nao no delta variavel do render.
func _tick_match(delta: float) -> void:
	if phase != Phase.FIGHTING:
		return

	if training_mode:
		_tick_training_regen(delta)
		if trials_enabled:
			tick_combo_trials(delta)
		_hot_reload_accum += delta
		if _hot_reload_accum >= 0.5:
			_hot_reload_accum = 0.0
			var recarregados := reload_changed_move_data()
			if recarregados > 0:
				banner_requested.emit("MOVE DATA RECARREGADO", str(recarregados) + " golpe(s) atualizado(s) dos .tres", Color(0.35, 0.9, 1.0), 1.0)
		return

	_timer_accum = maxf(0.0, _timer_accum - delta)
	var sec: int = ceili(_timer_accum)
	if sec != _last_displayed_sec:
		_last_displayed_sec = sec
		timer_changed.emit(_last_displayed_sec, false)

	if _timer_accum <= 0.0:
		_on_time_over()

func _tick_training_regen(delta: float) -> void:
	_p1_regen_cooldown = _regen_single_fighter(fighter_p1, delta, _p1_regen_cooldown, true)
	_p2_regen_cooldown = _regen_single_fighter(fighter_p2, delta, _p2_regen_cooldown, false)

func _regen_single_fighter(f: Fighter, delta: float, cooldown: float, is_p1: bool) -> float:
	if not f or not is_instance_valid(f):
		return cooldown
	var hp_comp := _get_health(f)
	if not hp_comp:
		return cooldown

	var prev_hp: int = _p1_last_hp if is_p1 else _p2_last_hp
	if hp_comp.current_health < prev_hp:
		cooldown = 1.2
	if is_p1:
		_p1_last_hp = hp_comp.current_health
	else:
		_p2_last_hp = hp_comp.current_health

	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
		return cooldown

	if hp_comp.current_health < hp_comp.max_health:
		var fsm = f.get("root_fsm")
		if fsm:
			var tags: Array[String] = fsm.get_tags()
			if "Hurt" in tags or "Juggling" in tags or "Knockdown" in tags or "Thrown" in tags or "KO" in tags:
				return cooldown
		hp_comp.heal(maxi(1, int(450.0 * delta)))
		if is_p1:
			_p1_last_hp = hp_comp.current_health
		else:
			_p2_last_hp = hp_comp.current_health
	return cooldown

func _on_fighter_died(_loser: Fighter) -> void:
	if training_mode:
		_schedule_training_revive(_loser)
		return
	if phase == Phase.ROUND_OVER or phase == Phase.MATCH_OVER or _ko_pending:
		return
	_ko_pending = true
	call_deferred("_resolve_ko_round_end")

func _schedule_training_revive(f: Fighter) -> void:
	_schedule_sequence("revive", 72, # 1.2s em frames de simulacao
		{"fighter": "p1" if f == fighter_p1 else "p2"})

func _heal_and_revive(f: Fighter) -> void:
	if not f or not is_instance_valid(f):
		return
	var hp := _get_health(f)
	if hp:
		hp.heal(hp.max_health)
	var stun_bar = f.get_component("StunBar")
	if stun_bar and stun_bar.has_method("subtract"):
		stun_bar.subtract(stun_bar.max_value)
	var guard_bar = f.get_component("GuardBar")
	if guard_bar and guard_bar.has_method("add"):
		guard_bar.add(guard_bar.max_value)
	var fsm = f.get("root_fsm")
	if fsm and "KO" in fsm.get_tags():
		fsm.change_state("IdleState", {})

func _resolve_ko_round_end() -> void:
	if not is_inside_tree() or phase == Phase.ROUND_OVER or phase == Phase.MATCH_OVER:
		_ko_pending = false
		return

	var h1 := _get_health(fighter_p1)
	var h2 := _get_health(fighter_p2)
	var dead1: bool = (h1 != null and h1.current_health <= 0)
	var dead2: bool = (h2 != null and h2.current_health <= 0)

	var title := "K.O.!"
	var sub := ""
	if dead1 and dead2:
		title = "DOUBLE K.O.!"
		sub = "EMPATE"
	elif dead2:
		p1_wins += 1
		sub = "PLAYER 1 VENCEU O ROUND"
	elif dead1:
		p2_wins += 1
		sub = "PLAYER 2 VENCEU O ROUND"

	_enter_round_over(title, sub, true)

func _on_time_over() -> void:
	if phase != Phase.FIGHTING:
		return
	var h1 := _get_health(fighter_p1)
	var h2 := _get_health(fighter_p2)
	var pct1: float = (float(h1.current_health) / float(h1.max_health)) if h1 else 1.0
	var pct2: float = (float(h2.current_health) / float(h2.max_health)) if h2 else 1.0

	var title := "TIME OVER!"
	var sub := ""
	if pct1 > pct2:
		p1_wins += 1
		sub = "PLAYER 1 VENCEU POR VIDA"
	elif pct2 > pct1:
		p2_wins += 1
		sub = "PLAYER 2 VENCEU POR VIDA"
	else:
		sub = "EMPATE"

	_enter_round_over(title, sub, false)

func _enter_round_over(title: String, sub: String, use_slowmo: bool) -> void:
	_sequence_token += 1
	_ko_pending = false
	phase = Phase.ROUND_OVER
	phase_changed.emit("ROUND_OVER")
	wins_changed.emit(p1_wins, p2_wins)

	banner_requested.emit(title, sub, Color(1.0, 0.28, 0.22), 1.8)

	# Determinismo etapa 1: sem slow-mo via Engine.time_scale, que
	# escalava o delta da fisica e mudava o estado da luta conforme
	# o relogio real. A pausa do K.O. continua, contada em frames
	# de simulacao (36 + 96 = os mesmos 0.6s + 1.6s de antes).
	_schedule_sequence("round_over", 36 if use_slowmo else 96,
		{"stage": 0 if use_slowmo else 1,
		"match_point": p1_wins >= rounds_to_win or p2_wins >= rounds_to_win})

func _advance_round_over(seq: Dictionary) -> void:
	if int(seq.get("stage", 1)) == 0:
		_schedule_sequence("round_over", 96,
			{"stage": 1, "match_point": bool(seq.get("match_point", false))})
		return
	if p1_wins >= rounds_to_win or p2_wins >= rounds_to_win:
		phase = Phase.MATCH_OVER
		phase_changed.emit("MATCH_OVER")
		var winner := "PLAYER 1 WINS!" if p1_wins >= rounds_to_win else "PLAYER 2 WINS!"
		banner_requested.emit(winner, "ENTER ou R: Revanche", Color(1.0, 0.88, 0.25), 999.0)
	else:
		current_round += 1
		_begin_round()

func _reset_fighters_for_round() -> void:
	_clear_projectiles()
	_reset_single_fighter(fighter_p1, p1_spawn_pos, 1.0)
	_reset_single_fighter(fighter_p2, p2_spawn_pos, -1.0)
	_p1_last_hp = _get_health(fighter_p1).max_health if _get_health(fighter_p1) else 1000
	_p2_last_hp = _get_health(fighter_p2).max_health if _get_health(fighter_p2) else 1000
	_p1_regen_cooldown = 0.0
	_p2_regen_cooldown = 0.0

func _clear_projectiles() -> void:
	# No harness headless nao ha current_scene; sem o fallback o
	# projetil da partida anterior vazava pra proxima.
	var scene_root := get_tree().current_scene \
		if get_tree() and get_tree().current_scene else get_parent()
	if not scene_root:
		return
	for child in scene_root.get_children():
		if child is HadoukenProjectile:
			child.queue_free()

func _reset_single_fighter(f: Fighter, spawn_pos: Vector2, initial_dir: float) -> void:
	if not f or not is_instance_valid(f):
		return
	f.set_sim_position(spawn_pos)
	if f.has_method("reset_stance"):
		f.reset_stance()
	if f.has_method("reset_combo_budget"):
		f.reset_combo_budget()
	if f.has_method("reset_cooldowns"):
		f.reset_cooldowns()
	if f.has_method("reset_conditional_round"):
		f.reset_conditional_round()
	if f.has_method("reset_statuses"):
		f.reset_statuses()
	if f.has_method("reset_armor"):
		f.reset_armor()
	f.velocity = Vector2.ZERO
	if "pre_slide_velocity" in f:
		f.pre_slide_velocity = Vector2.ZERO
	f.modulate = Color.WHITE

	var hitstop = f.get_component("HitstopComponent")
	if hitstop:
		hitstop.time_left = 0.0
		if "anim_sprite" in hitstop and hitstop.anim_sprite:
			hitstop.anim_sprite.position.x = hitstop._base_sprite_x
			hitstop.anim_sprite.play()

	var hitbox = f.get_component("HitboxComponent")
	if hitbox and hitbox.has_method("disable_box"):
		hitbox.disable_box()
	var hurtbox = f.get_component("HurtboxComponent")
	if hurtbox:
		if hurtbox.has_method("cancel_invuln"):
			hurtbox.cancel_invuln()
		if hurtbox.has_method("enable_box"):
			hurtbox.enable_box()
	var thb = f.get_component("ThrowHurtboxComponent")
	if thb:
		if thb.has_method("cancel_invuln"):
			thb.cancel_invuln()
		if thb.has_method("enable_box"):
			thb.enable_box()

	var hp := _get_health(f)
	if hp:
		hp.heal(hp.max_health)
	var guard_bar = f.get_component("GuardBar")
	if guard_bar and guard_bar.has_method("add"):
		guard_bar.add(guard_bar.max_value)
	var stun_bar = f.get_component("StunBar")
	if stun_bar and stun_bar.has_method("subtract"):
		stun_bar.subtract(stun_bar.max_value)
	var combo = f.get_component("ScalingComboComponent")
	if combo and combo.has_method("reset_combo"):
		combo.reset_combo()
	var posture = f.get_component("PostureComponent")
	if posture and posture.has_method("apply"):
		posture.apply("stand")

	var fsm = f.get("root_fsm")
	if fsm and fsm.has_method("change_state"):
		fsm.change_state("IdleState", {})

	var fc = f.get_component("FacingComponent")
	if fc and fc.has_method("set_facing"):
		fc.set_facing(initial_dir)

func _reset_super_meter(f: Fighter) -> void:
	if not f or not is_instance_valid(f):
		return
	var meter = f.get_component("MeterBar")
	if meter and meter.has_method("subtract"):
		meter.subtract(meter.max_value)

func _get_health(f: Fighter) -> HealthComponent:
	if not f or not is_instance_valid(f):
		return null
	return f.get_component("HealthComponent") as HealthComponent


# --- Autoria visual de hitbox/hurtbox no treino (B) ---

func set_box_authoring_enabled(enabled: bool) -> void:
	if enabled and not training_mode:
		box_authoring_enabled = false
		box_authoring_changed.emit("", false)
		return
	box_authoring_enabled = enabled
	if enabled:
		_box_states = _collect_p1_move_states()
		_box_index = clampi(_box_index, 0, maxi(_box_states.size() - 1, 0))
		_box_message = ""
		_load_box_draft()
		Engine.time_scale = 0.0
		_freeze_fighter(fighter_p1)
		_freeze_fighter(fighter_p2)
		if fighter_p1: fighter_p1.velocity = Vector2.ZERO
		if fighter_p2: fighter_p2.velocity = Vector2.ZERO
		_apply_box_preview()
		banner_requested.emit("AUTORIA DE CAIXAS", "B/Esc cancela | Enter grava no .tres", Color(1.0, 0.45, 0.35), 1.2)
	else:
		Engine.time_scale = 1.0
		_box_dirty = false
		if _box_overlay:
			_box_overlay.set_boxes(Rect2(), Rect2(), false)
		if training_mode:
			_clear_fighter_override(fighter_p1)
			_apply_dummy_override()
	box_authoring_changed.emit(box_authoring_text(), box_authoring_enabled)

func _collect_p1_move_states() -> Array:
	var states: Array = []
	var seen := {}
	if fighter_p1:
		var all: Array = []
		_collect_move_states_from(fighter_p1, all)
		for state in all:
			var path: String = state.move_data.resource_path
			if path != "" and not seen.has(path):
				seen[path] = true
				states.append(state)
	states.sort_custom(func(a, b): return a.move_data.resource_path < b.move_data.resource_path)
	return states

func _box_state():
	if _box_states.is_empty():
		return null
	return _box_states[clampi(_box_index, 0, _box_states.size() - 1)]

func _load_box_draft() -> void:
	var state = _box_state()
	_box_dirty = false
	_box_frame = 0
	if not state:
		return
	if String(state.move_data.anim_close) == "":
		_box_variant = "hitbox"
	elif _box_variant not in ["close", "far"]:
		_box_variant = "close"
	var fields: Dictionary = BoxAuthoringScript.variant_fields(state.move_data, _box_variant)
	_box_draft_offset = state.move_data.get(fields["offset"])
	_box_draft_size = state.move_data.get(fields["size"])

func _box_sprite() -> AnimatedSprite2D:
	return fighter_p1.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D if fighter_p1 else null

func _box_animation() -> String:
	var state = _box_state()
	if not state:
		return ""
	return String(BoxAuthoringScript.variant_fields(state.move_data, _box_variant)["animation"])

func _box_frame_count() -> int:
	var sprite := _box_sprite()
	var anim := _box_animation()
	if sprite and sprite.sprite_frames and anim != "" and sprite.sprite_frames.has_animation(anim):
		return maxi(sprite.sprite_frames.get_frame_count(anim), 1)
	return 1

func _apply_box_preview() -> void:
	if not box_authoring_enabled or not fighter_p1:
		return
	var sprite := _box_sprite()
	var anim := _box_animation()
	if sprite and anim != "" and sprite.sprite_frames and sprite.sprite_frames.has_animation(anim):
		sprite.animation = anim
		sprite.frame = clampi(_box_frame, 0, _box_frame_count() - 1)
		sprite.pause()
	var facing_comp = fighter_p1.get_component("FacingComponent")
	var facing := float(facing_comp.current_facing) if facing_comp else 1.0
	var center := fighter_p1.global_position + Vector2(_box_draft_offset.x * facing, _box_draft_offset.y)
	var hit := Rect2(center - _box_draft_size * 0.5, _box_draft_size)
	var hurt := Rect2()
	var hurt_comp = fighter_p1.get_component("HurtboxComponent")
	if hurt_comp:
		hurt = hurt_comp.world_rect()
	if _box_overlay:
		_box_overlay.set_boxes(hit, hurt, true)
	box_authoring_changed.emit(box_authoring_text(), true)

func box_authoring_text() -> String:
	var state = _box_state()
	if not state:
		return "AUTORIA DE CAIXAS (B)\nNenhum golpe com .tres no P1"
	var md = state.move_data
	var anim := _box_animation()
	# Frame data real da variante mostrada (etapa 2): close tem
	# active/recovery proprios no .tres; base e a variante far.
	var active := int(md.active_frames)
	var recovery := int(md.recovery_frames)
	if _box_variant == "close" and int(md.active_frames_close) > 0:
		active = int(md.active_frames_close)
		recovery = int(md.recovery_frames_close)
	var total := int(md.startup_frames) + active + recovery
	var spawn_txt := " | spawn frame %d" % int(md.spawn_tick) \
		if int(md.spawn_tick) > 0 else ""
	var lines: Array[String] = []
	lines.append("AUTORIA DE CAIXAS (B) - %s" % String(state.name))
	lines.append("%s | variante %s" % [md.resource_path.get_file(), _box_variant])
	lines.append("anim %s frame %d/%d | startup %d active %d recovery %d total %df%s" % [
		anim if anim != "" else "-", _box_frame + 1, _box_frame_count(),
		int(md.startup_frames), active, recovery, total, spawn_txt])
	lines.append("hitbox offset %s tamanho %s%s" % [_box_draft_offset, _box_draft_size,
		"  *nao gravado" if _box_dirty else ""])
	lines.append("hurtbox verde: por postura, so visualizacao")
	if _box_message != "":
		lines.append(_box_message)
	lines.append("[ ] golpe | Tab close/far | , . frame")
	lines.append("setas move | Shift+setas tamanho | R desfaz")
	lines.append("Enter grava no .tres | Esc/B cancela")
	return "\n".join(lines)

func _handle_box_authoring_input(event: InputEventKey) -> void:
	var key := event.physical_keycode
	var step := 5.0 if event.ctrl_pressed else 1.0
	match key:
		KEY_B, KEY_ESCAPE:
			set_box_authoring_enabled(false)
			return
		KEY_BRACKETLEFT:
			_box_index = wrapi(_box_index - 1, 0, maxi(_box_states.size(), 1))
			_load_box_draft()
		KEY_BRACKETRIGHT:
			_box_index = wrapi(_box_index + 1, 0, maxi(_box_states.size(), 1))
			_load_box_draft()
		KEY_TAB:
			_box_variant = "far" if _box_variant == "close" else "close"
			_load_box_draft()
		KEY_COMMA:
			_box_frame = wrapi(_box_frame - 1, 0, _box_frame_count())
		KEY_PERIOD:
			_box_frame = wrapi(_box_frame + 1, 0, _box_frame_count())
		KEY_R:
			_load_box_draft()
			_box_message = "rascunho desfeito"
		KEY_ENTER, KEY_KP_ENTER:
			save_box_authoring()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			var delta := Vector2.ZERO
			if key == KEY_LEFT: delta.x = -step
			elif key == KEY_RIGHT: delta.x = step
			elif key == KEY_UP: delta.y = -step
			else: delta.y = step
			if event.shift_pressed:
				_box_draft_size = BoxAuthoringScript.adjust_size(_box_draft_size, delta)
			else:
				var facing_comp = fighter_p1.get_component("FacingComponent") if fighter_p1 else null
				var facing := float(facing_comp.current_facing) if facing_comp else 1.0
				delta.x *= facing
				_box_draft_offset = BoxAuthoringScript.adjust_offset(_box_draft_offset, delta)
			_box_dirty = true
			_box_message = ""
		_:
			return
	_apply_box_preview()

# Grava o rascunho. path_override grava copia em outro caminho (testes),
# sem tocar no .tres real nem nos valores em memoria.
func save_box_authoring(path_override: String = "") -> Error:
	var state = _box_state()
	if not state:
		return ERR_INVALID_PARAMETER
	var err: Error = BoxAuthoringScript.save_draft(state.move_data, _box_variant,
		_box_draft_offset, _box_draft_size, path_override)
	if err != OK:
		_box_message = "erro ao gravar (%d); nada mudou" % err
		return err
	if path_override == "":
		for s in _collect_move_states():
			if s.move_data.resource_path == state.move_data.resource_path:
				s.move_data = state.move_data
				s._apply_move_data()
		_move_data_hashes[state.move_data.resource_path] = _move_data_file_hash(state.move_data.resource_path)
		_box_dirty = false
		_box_message = "gravado em " + state.move_data.resource_path.get_file()
	return OK


# --- Hot-reload de move data (.tres) no modo treino ---

func _collect_move_states() -> Array:
	var states: Array = []
	for f in [fighter_p1, fighter_p2]:
		if f:
			_collect_move_states_from(f, states)
	return states

func _collect_move_states_from(node: Node, states: Array) -> void:
	if node is State and (node as State).move_data:
		states.append(node)
	for child in node.get_children():
		_collect_move_states_from(child, states)

func _move_data_file_hash(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	return FileAccess.get_file_as_string(path).hash()

func _snapshot_move_data_hashes() -> void:
	_move_data_hashes.clear()
	for state in _collect_move_states():
		var path: String = state.move_data.resource_path
		if path != "" and not _move_data_hashes.has(path):
			_move_data_hashes[path] = _move_data_file_hash(path)

# Recarrega os .tres cujo conteudo mudou desde o ultimo snapshot e reaplica
# os numeros nos estados. Retorna quantos estados foram atualizados.
func reload_changed_move_data() -> int:
	var atualizados := 0
	var recarregados: Dictionary = {}
	for state in _collect_move_states():
		var path: String = state.move_data.resource_path
		if path == "":
			continue
		var hash_atual := _move_data_file_hash(path)
		if _move_data_hashes.get(path, 0) == hash_atual:
			continue
		if not recarregados.has(path):
			recarregados[path] = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		var novo = recarregados[path]
		if novo:
			state.move_data = novo
			state._apply_move_data()
			atualizados += 1
	for path in recarregados:
		_move_data_hashes[path] = _move_data_file_hash(path)
	return atualizados


# --- Gravacao/reproducao de inputs do dummy no treino (F5/F6) ---

func _capture_p1_frame() -> Dictionary:
	var pressed: Array = []
	var held: Array = []
	var released: Array = []
	for btn in DUMMY_BUTTONS:
		if Input.is_action_just_pressed("p1_" + btn):
			pressed.append(btn)
		if Input.is_action_pressed("p1_" + btn):
			held.append(btn)
		if Input.is_action_just_released("p1_" + btn):
			released.append(btn)
	var dir := Vector2(
		signf(Input.get_axis("p1_left", "p1_right")),
		signf(Input.get_axis("p1_up", "p1_down")))
	return {"dir": dir, "pressed": pressed, "held": held, "released": released}

func _apply_frame_to_opponent(frame: Dictionary) -> void:
	var inp := _opponent_input()
	if not inp:
		return
	inp.override_active = true
	inp.override_direction = frame["dir"]
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = (frame["pressed"] as Array).duplicate()
	inp.override_held_list = (frame["held"] as Array).duplicate()
	inp.override_just_released_list = (frame["released"] as Array).duplicate()

func start_dummy_recording() -> void:
	dummy_playing = false
	dummy_recording = true
	dummy_record_frames.clear()
	dummy_play_index = 0
	# Player1 fica parado; o controle passa pro oponente.
	var inp1 = fighter_p1.get_component("InputComponent") if fighter_p1 else null
	if inp1:
		inp1.override_active = true
		inp1.override_direction = Vector2.ZERO
	banner_requested.emit("GRAVANDO DUMMY", "Voce controla o oponente | F5 para parar", Color(1.0, 0.35, 0.2), 1.4)

func record_dummy_frame(frame: Dictionary) -> void:
	dummy_record_frames.append(frame)
	_apply_frame_to_opponent(frame)

func stop_dummy_recording() -> void:
	dummy_recording = false
	_clear_fighter_override(fighter_p1)
	_clear_opponent_override()
	_apply_dummy_override()
	var dur := float(dummy_record_frames.size()) / 60.0
	banner_requested.emit("GRAVACAO PRONTA", "%.1fs gravados | F6 reproduz em loop" % dur, Color(0.35, 0.9, 1.0), 1.4)

func start_dummy_playback() -> void:
	if dummy_record_frames.is_empty():
		banner_requested.emit("SEM GRAVACAO", "F5 grava o dummy primeiro", Color(1.0, 0.85, 0.25), 1.2)
		return
	dummy_recording = false
	dummy_playing = true
	dummy_play_index = 0
	var dur := float(dummy_record_frames.size()) / 60.0
	banner_requested.emit("REPRODUZINDO DUMMY", "Loop de %.1fs | F6 para parar" % dur, Color(0.35, 0.9, 1.0), 1.4)

# Aplica o proximo frame gravado no oponente (com loop) e o retorna.
func playback_dummy_tick() -> Dictionary:
	if dummy_record_frames.is_empty():
		return {}
	var frame: Dictionary = dummy_record_frames[dummy_play_index % dummy_record_frames.size()]
	dummy_play_index = (dummy_play_index + 1) % dummy_record_frames.size()
	_apply_frame_to_opponent(frame)
	return frame

func stop_dummy_playback() -> void:
	dummy_playing = false
	dummy_play_index = 0
	_clear_opponent_override()
	_apply_dummy_override()
	banner_requested.emit("REPRODUCAO PARADA", "F6 reproduz de novo", Color(0.35, 0.9, 1.0), 1.0)


# --- Combo Trials guiados no treino (F9 liga/desliga, F10 pula) ---

func _load_trials_for_p1() -> void:
	_trials.clear()
	var cid: String = fighter_p1.character_id if fighter_p1 else "balanced"
	for path in TRIAL_PATHS:
		var data = load(path)
		if data and data.is_valid() and data.character_id == cid:
			_trials.append(data)

func current_trial():
	if _trials.is_empty():
		return null
	return _trials[trial_index % _trials.size()]

func set_combo_trials(enabled: bool) -> void:
	trials_enabled = enabled and training_mode
	if trials_enabled:
		_load_trials_for_p1()
		trial_index = 0
		_reset_trial_attempt()
		reset_positions()
		var t = current_trial()
		banner_requested.emit("COMBO TRIALS",
			(t.title if t else "") + " | F9 desliga, F10 pula",
			Color(0.35, 0.9, 1.0), 1.4)
	else:
		trial_step = 0
		combo_trials_changed.emit("", false)
		if enabled:
			banner_requested.emit("COMBO TRIALS", "So no modo treino (F1)",
				Color(1.0, 0.85, 0.25), 1.2)
		else:
			banner_requested.emit("COMBO TRIALS DESLIGADO", "F9 liga de novo",
				Color(0.35, 0.9, 1.0), 1.0)

func _reset_trial_attempt() -> void:
	trial_step = 0
	_trial_elapsed = 0.0
	_emit_trial_checklist()

func _emit_trial_checklist() -> void:
	combo_trials_changed.emit(trial_checklist_text(), trials_enabled)

func trial_checklist_text() -> String:
	var t = current_trial()
	if not trials_enabled or t == null:
		return ""
	var lines: Array[String] = []
	lines.append("COMBO TRIAL %d/%d - %s" % [trial_index + 1, _trials.size(), t.title])
	for i in range(t.step_labels.size()):
		var mark := "[ ]"
		if i < trial_step:
			mark = "[x]"
		elif i == trial_step:
			mark = "[>]"
		lines.append("%s %s" % [mark, t.step_labels[i]])
	lines.append(InputPromptsScript.buttons_prompt_line(prompt_device))
	lines.append("F9 desliga | F10 pula | F3 reseta")
	return "\n".join(lines)

# Hit-confirm do P1 (signal do CancelComponent). Golpe certo marca o
# passo; golpe errado com progresso reinicia a tentativa e as posicoes.
func on_trial_hit(move_name: String) -> void:
	if not trials_enabled or not training_mode:
		return
	var t = current_trial()
	if t == null or trial_step >= t.steps.size():
		return
	if move_name == t.steps[trial_step]:
		trial_step += 1
		_trial_elapsed = 0.0
		if trial_step >= t.steps.size():
			advance_trial(true)
		else:
			_emit_trial_checklist()
	elif trial_step > 0:
		banner_requested.emit("ERROU O PASSO", "Tentativa reiniciada",
			Color(1.0, 0.35, 0.2), 1.0)
		_reset_trial_attempt()
		reset_positions()

func advance_trial(completed: bool) -> void:
	if _trials.is_empty():
		return
	var finished = current_trial()
	trial_index = (trial_index + 1) % _trials.size()
	_reset_trial_attempt()
	reset_positions()
	var next = current_trial()
	if completed:
		banner_requested.emit("TRIAL COMPLETO!",
			(finished.title if finished else "") + " -> " + (next.title if next else ""),
			Color(0.4, 1.0, 0.5), 1.6)
	else:
		banner_requested.emit("PROXIMO TRIAL",
			next.title if next else "", Color(0.35, 0.9, 1.0), 1.2)

# Timeout entre passos e dummy caindo (knockdown/KO) reiniciam a tentativa.
func tick_combo_trials(delta: float) -> void:
	var t = current_trial()
	if t == null or trial_step == 0:
		return
	_trial_elapsed += delta
	var dummy_down := false
	if fighter_p2:
		var fsm = fighter_p2.get("root_fsm")
		if fsm:
			var tags: Array[String] = fsm.get_tags()
			dummy_down = "Knockdown" in tags or "KO" in tags
	if dummy_down or _trial_elapsed > t.timeout_sec:
		banner_requested.emit("TENTATIVA REINICIADA",
			"Dummy caiu" if dummy_down else "Tempo esgotado entre passos",
			Color(1.0, 0.85, 0.25), 1.0)
		_reset_trial_attempt()
		reset_positions()


# --- Frame meter + painel de frame data no treino (F11) ---

func set_frame_data_enabled(enabled: bool) -> void:
	frame_data_enabled = enabled and training_mode
	if frame_data_enabled:
		banner_requested.emit("FRAME DATA", "F11 desliga | golpe do P1 + vantagem medida",
			Color(0.35, 0.9, 1.0), 1.2)
	elif enabled:
		banner_requested.emit("FRAME DATA", "So no modo treino (F1)",
			Color(1.0, 0.85, 0.25), 1.2)
	else:
		banner_requested.emit("FRAME DATA DESLIGADO", "F11 liga de novo",
			Color(0.35, 0.9, 1.0), 1.0)
	frame_data_changed.emit(frame_data_snapshot(), frame_data_enabled)

func _fd_active_leaf(f: Fighter):
	if not f:
		return null
	var fsm = f.get("root_fsm")
	return fsm.get_active_leaf() if fsm and fsm.has_method("get_active_leaf") else null

func _fd_is_attack_leaf(leaf) -> bool:
	return leaf != null and int(leaf.get("cancel_tier_dim")) >= 1

func _fd_start_record(leaf) -> Dictionary:
	# Numeros do .tres quando o estado tem move_data; senao os exports do
	# estado (que o _apply_move_data ja preencheu a partir do .tres).
	# Etapa 2: active/recovery sao reais; na variante close valem os
	# campos _close, resolvidos pelo AttackComponent no begin.
	var md = leaf.get("move_data")
	var active_tres := int(md.active_frames) if md else int(leaf.get("active_frames"))
	var recovery_tres := int(md.recovery_frames) if md else int(leaf.get("recovery_frames"))
	var variant := ""
	# Whiff-lag declarativo: mult do .tres e recovery efetiva
	# no whiff (variante resolvida), pro painel F11 mostrar ao
	# lado da recovery normal.
	var whiff_mult := float(md.whiff_recovery_multiplier) if md \
		else float(leaf.get("whiff_recovery_multiplier"))
	var whiff_recovery := AttackComponent.whiff_recovery_for(
		recovery_tres, whiff_mult)
	var atk = fighter_p1.get_component("AttackComponent") if fighter_p1 else null
	if atk and atk.has_method("current_move_state") and atk.current_move_state() == leaf:
		active_tres = atk.current_active_frames()
		recovery_tres = atk.current_recovery_frames()
		variant = atk.current_variant()
		whiff_mult = atk.current_whiff_multiplier()
		whiff_recovery = atk.current_whiff_recovery_frames()
	var rec := {
		"name": String(leaf.name),
		"leaf_id": leaf.get_instance_id(),
		"variant": variant,
		"spawn_tick": int(md.spawn_tick) if md else int(leaf.get("spawn_tick")) \
			if leaf.get("spawn_tick") != null else 0,
		"startup_tres": int(md.startup_frames) if md else int(leaf.get("startup_frames")),
		"active_tres": active_tres,
		"recovery_tres": recovery_tres,
		"whiff_multiplier": whiff_mult,
		"whiff_recovery_tres": whiff_recovery,
		"combo_budget_cost": int(leaf.get("combo_budget_cost")),
		"cooldown_frames": int(leaf.get("cooldown_frames")),
		"cooldown_group": String(leaf.get("cooldown_group")),
		"cooldown_start": String(leaf.get("cooldown_start")),
		"conditional_trigger": String(leaf.get("conditional_trigger")),
		"conditional_uses": int(leaf.get("conditional_uses_per_match")),
		"conditional_multiplier": float(
			leaf.get("conditional_damage_multiplier")),
		"conditional_launch": bool(leaf.get("conditional_launch")),
		"status_id": String(leaf.get("status_id")),
		"status_duration": int(leaf.get("status_duration_frames")),
		"status_clear_on_hit": bool(leaf.get("status_clear_on_hit")),
		"armor_start": int(leaf.get("armor_start_frame")),
		"armor_end": int(leaf.get("armor_end_frame")),
		"armor_max_hits": int(leaf.get("armor_max_hits")),
		"armor_multiplier": float(
			leaf.get("armor_damage_multiplier")),
		"armor_vs": String(leaf.get("armor_vs")),
		"armor_delay": int(
			leaf.get("armor_absorb_delay_frames")),
		"hitstun_sec": float(md.hitstun) if md else float(leaf.get("hitstun")),
		"phase": "startup",
		"elapsed": 0,
		"last_counted_elapsed": -1,
		"count_startup": 0,
		"count_active": 0,
		"count_recovery": 0,
		"running": true,
		"contact_frame": 0,
	}
	return rec

func _fd_classify_phase(leaf, elapsed: int) -> String:
	var atk = fighter_p1.get_component("AttackComponent") if fighter_p1 else null
	if atk and atk.has_method("current_move_state") and atk.current_move_state() == leaf:
		var phase: String = atk.current_phase()
		return phase if phase != "none" else "recovery"
	if leaf is ProjectileAttackState:
		var clock := int(leaf.get("_clock"))
		if clock < int(leaf.get("spawn_tick")):
			return "startup"
		if clock <= int(leaf.get("startup_frames")) + int(leaf.get("active_frames")):
			return "active"
		return "recovery"
	if elapsed <= int(leaf.get("startup_frames")):
		return "startup"
	var hitbox = fighter_p1.get_component("HitboxComponent") if fighter_p1 else null
	if hitbox and hitbox.has_method("is_active") and hitbox.is_active():
		return "active"
	return "recovery"

# Frame atual do golpe no relogio dele (congela na pausa de carga/
# viagem, igual a contagem que encerra o golpe). Shoryuken nao tem
# relogio proprio (fim pela fisica): vale state_frames.
func _fd_elapsed(leaf) -> int:
	var atk = fighter_p1.get_component("AttackComponent") if fighter_p1 else null
	if atk and atk.has_method("current_move_state") and atk.current_move_state() == leaf:
		return atk.clock_elapsed()
	if leaf is ProjectileAttackState:
		return int(leaf.get("_clock"))
	return int(leaf.get("state_frames"))

func _tick_frame_data() -> void:
	_fd_tick += 1
	var leaf = _fd_active_leaf(fighter_p1)
	if _fd_is_attack_leaf(leaf):
		var elapsed := _fd_elapsed(leaf)
		if _fd_current.is_empty() or int(_fd_current["leaf_id"]) != leaf.get_instance_id() \
				or elapsed < int(_fd_current["elapsed"]):
			if not _fd_current.is_empty():
				_fd_current["running"] = false
				_fd_current["phase"] = "done"
				_fd_last = _fd_current
			_fd_current = _fd_start_record(leaf)
		_fd_current["elapsed"] = elapsed
		_fd_current["phase"] = _fd_classify_phase(leaf, elapsed)
		# Conta cada frame do golpe uma vez (hitstop congela state_frames,
		# entao nao infla as fases).
		if elapsed != int(_fd_current["last_counted_elapsed"]) and elapsed > 0:
			_fd_current["last_counted_elapsed"] = elapsed
			var key := "count_" + String(_fd_current["phase"])
			if _fd_current.has(key):
				_fd_current[key] = int(_fd_current[key]) + 1
	elif not _fd_current.is_empty():
		_fd_current["running"] = false
		_fd_current["phase"] = "done"
		_fd_last = _fd_current
		_fd_current = {}
	_resolve_frame_data_pending()
	if frame_data_enabled:
		frame_data_changed.emit(frame_data_snapshot(), true)

# Golpe do P1 conectou no P2 (signal da HurtboxComponent do P2).
func on_frame_data_strike(attacker: Node, is_blocking: bool, hitstun_sec: float, target_type: String) -> void:
	if not training_mode or attacker != fighter_p1:
		return
	var rec: Dictionary = _fd_current if not _fd_current.is_empty() else _fd_last
	var contact_frame := int(rec.get("elapsed", 0)) if not rec.is_empty() else 0
	if not rec.is_empty():
		rec["contact_frame"] = contact_frame
	if target_type not in ["hurt", "block"]:
		_fd_note = "ultimo contato: %s (sem vantagem simples)" % target_type
		_fd_pending.clear()
		if frame_data_enabled:
			frame_data_changed.emit(frame_data_snapshot(), true)
		return
	_fd_note = ""
	# Vantagem teorica imediata quando o .tres define o ciclo inteiro;
	# a medida (abaixo) sobrescreve quando os dois voltam a agir.
	if not rec.is_empty() and FrameDataScript.has_explicit_total(
			int(rec["active_tres"]), int(rec["recovery_tres"])) and contact_frame > 0:
		var total := FrameDataScript.total_frames(int(rec["startup_tres"]),
			int(rec["active_tres"]), int(rec["recovery_tres"]))
		var adv := FrameDataScript.theoretical_advantage(hitstun_sec, total, contact_frame)
		if is_blocking:
			_fd_advantage_block = adv
		else:
			_fd_advantage_hit = adv
		_fd_advantage_source = "teorica (.tres)"
	var leaf = _fd_active_leaf(fighter_p1)
	_fd_pending = {
		"is_blocking": is_blocking,
		"contact_tick": _fd_tick,
		"attacker_leaf_id": leaf.get_instance_id() if leaf else 0,
		"attacker_last_elapsed": int(leaf.get("state_frames")) if leaf else 0,
		# Projétil pode conectar com o atacante ja livre.
		"attacker_free_tick": _fd_tick if not _fd_is_attack_leaf(leaf) else -1,
		"defender_free_tick": -1,
	}
	if frame_data_enabled:
		frame_data_changed.emit(frame_data_snapshot(), true)

func _resolve_frame_data_pending() -> void:
	if _fd_pending.is_empty():
		return
	if _fd_tick - int(_fd_pending["contact_tick"]) > 600:
		_fd_pending.clear()
		_fd_note = "medicao de vantagem expirou"
		return
	if int(_fd_pending["attacker_free_tick"]) < 0:
		var leaf = _fd_active_leaf(fighter_p1)
		var elapsed := int(leaf.get("state_frames")) if leaf else 0
		# Livre = saiu do golpe (neutro ou cancelou pro proximo).
		if not _fd_is_attack_leaf(leaf) \
				or leaf.get_instance_id() != int(_fd_pending["attacker_leaf_id"]) \
				or elapsed < int(_fd_pending["attacker_last_elapsed"]):
			_fd_pending["attacker_free_tick"] = _fd_tick
		else:
			_fd_pending["attacker_last_elapsed"] = elapsed
	if int(_fd_pending["defender_free_tick"]) < 0 and fighter_p2:
		var fsm = fighter_p2.get("root_fsm")
		var tags: Array = fsm.get_tags() if fsm else []
		if not ("Hurt" in tags or "Blocking" in tags):
			_fd_pending["defender_free_tick"] = _fd_tick
	if int(_fd_pending["attacker_free_tick"]) >= 0 \
			and int(_fd_pending["defender_free_tick"]) >= 0:
		var adv := FrameDataScript.measured_advantage(
			int(_fd_pending["attacker_free_tick"]),
			int(_fd_pending["defender_free_tick"]))
		if bool(_fd_pending["is_blocking"]):
			_fd_advantage_block = adv
		else:
			_fd_advantage_hit = adv
		_fd_advantage_source = "medida na pratica"
		_fd_pending.clear()

func frame_data_snapshot() -> Dictionary:
	var rec: Dictionary = _fd_current if not _fd_current.is_empty() else _fd_last
	var snap := {
		"enabled": frame_data_enabled,
		"move_name": "",
		"phase": "none",
		"elapsed": 0,
		"running": false,
		"startup": 0, "active": 0, "recovery": 0, "total": 0,
		"startup_tres": 0, "active_tres": 0, "recovery_tres": 0,
		"whiff_multiplier": 1.0, "whiff_recovery": 0,
		"combo_budget_cost": 0,
		"combo_budget_meter": 0, "combo_budget_cap": 0,
		"combo_budget_above_cap": false,
		"combo_budget_damage_factor": 1.0,
		"combo_budget_pushback_factor": 1.0,
		"cooldown_frames": 0, "cooldown_group": "",
		"cooldown_start": "uso", "cooldown_remaining": 0,
		"cooldown_pending": false,
		"conditional_trigger": "", "conditional_uses": 0,
		"conditional_uses_left": 0,
		"conditional_multiplier": 1.0,
		"conditional_launch": false,
		"conditional_whiffs": 0,
		"status_id": "", "status_duration": 0,
		"status_clear_on_hit": true,
		"status_defender": "-",
		"armor_start": 0, "armor_end": 0,
		"armor_max_hits": 0, "armor_multiplier": 1.0,
		"armor_vs": "", "armor_delay": 0,
		"armor_defender": "-",
		"hitstun_frames": 0,
		"contact_frame": 0,
		"variant": "",
		"spawn_tick": 0,
		"advantage_hit": _fd_advantage_hit,
		"advantage_block": _fd_advantage_block,
		"advantage_source": _fd_advantage_source,
		"measuring": not _fd_pending.is_empty(),
		"note": _fd_note,
	}
	# Orcamento de combo do defensor (P2), ao vivo: medidor,
	# teto e fatores efetivos se estiver no teto.
	if fighter_p2:
		snap["combo_budget_meter"] = int(
			fighter_p2.combo_budget_meter)
		snap["combo_budget_cap"] = int(
			fighter_p2.combo_budget_cap())
		snap["combo_budget_above_cap"] = bool(
			fighter_p2.combo_budget_above_cap())
		snap["combo_budget_damage_factor"] = float(
			fighter_p2.combo_budget_damage_factor())
		snap["combo_budget_pushback_factor"] = float(
			fighter_p2.combo_budget_pushback_factor())
		if fighter_p2.has_method("status_text"):
			snap["status_defender"] = String(
				fighter_p2.status_text())
		if fighter_p2.has_method("armor_text"):
			snap["armor_defender"] = String(
				fighter_p2.armor_text())
	if rec.is_empty():
		return snap
	if fighter_p1:
		var leaf_cd = fighter_p1.root_fsm.find_state_recursive(
			String(rec["name"])) if fighter_p1.root_fsm else null
		if leaf_cd:
			snap["cooldown_remaining"] = int(
				fighter_p1.cooldown_remaining_for_state(leaf_cd))
			snap["cooldown_pending"] = bool(
				fighter_p1.cooldown_is_pending_for_state(leaf_cd))
			snap["conditional_uses_left"] = int(
				fighter_p1.conditional_uses_left(
					String(rec["name"]),
					int(rec.get("conditional_uses", 0))))
			snap["conditional_whiffs"] = int(
				fighter_p1.conditional_whiffs(String(rec["name"])))
	# Segmentos do meter: frame data real do .tres (etapa 2), ja com a
	# variante close/far resolvida no record.
	var startup := int(rec["startup_tres"])
	var active := int(rec["active_tres"])
	var recovery := int(rec["recovery_tres"])
	snap.merge({
		"move_name": String(rec["name"]),
		"phase": String(rec["phase"]),
		"elapsed": int(rec["elapsed"]),
		"running": bool(rec["running"]),
		"startup": startup, "active": active, "recovery": recovery,
		"total": FrameDataScript.total_frames(startup, active, recovery),
		"startup_tres": int(rec["startup_tres"]),
		"active_tres": int(rec["active_tres"]),
		"recovery_tres": int(rec["recovery_tres"]),
		"whiff_multiplier": float(rec.get("whiff_multiplier", 1.0)),
		"whiff_recovery": int(rec.get("whiff_recovery_tres", recovery)),
		"combo_budget_cost": int(rec.get("combo_budget_cost", 0)),
		"cooldown_frames": int(rec.get("cooldown_frames", 0)),
		"cooldown_group": String(rec.get("cooldown_group", "")),
		"cooldown_start": String(rec.get("cooldown_start", "uso")),
		"conditional_trigger": String(
			rec.get("conditional_trigger", "")),
		"conditional_uses": int(rec.get("conditional_uses", 0)),
		"conditional_multiplier": float(
			rec.get("conditional_multiplier", 1.0)),
		"conditional_launch": bool(
			rec.get("conditional_launch", false)),
		"status_id": String(rec.get("status_id", "")),
		"status_duration": int(rec.get("status_duration", 0)),
		"status_clear_on_hit": bool(
			rec.get("status_clear_on_hit", true)),
		"armor_start": int(rec.get("armor_start", 0)),
		"armor_end": int(rec.get("armor_end", 0)),
		"armor_max_hits": int(
			rec.get("armor_max_hits", 0)),
		"armor_multiplier": float(
			rec.get("armor_multiplier", 1.0)),
		"armor_vs": String(rec.get("armor_vs", "")),
		"armor_delay": int(rec.get("armor_delay", 0)),
		"hitstun_frames": FrameDataScript.stun_frames(float(rec["hitstun_sec"])),
		"contact_frame": int(rec["contact_frame"]),
		"variant": String(rec.get("variant", "")),
		"spawn_tick": int(rec.get("spawn_tick", 0)),
	}, true)
	return snap

func frame_data_text() -> String:
	var s := frame_data_snapshot()
	if String(s["move_name"]) == "":
		return "FRAME DATA (F11)\nFaca um golpe com o P1"
	var lines: Array[String] = []
	var variant_txt := " (%s)" % String(s["variant"]) if String(s["variant"]) != "" else ""
	lines.append("FRAME DATA (F11) - %s%s" % [s["move_name"], variant_txt])
	lines.append("fase: %s  frame %d/%d" % [s["phase"], s["elapsed"], maxi(int(s["total"]), int(s["elapsed"]))])
	var spawn_txt := " | spawn frame %d" % int(s["spawn_tick"]) \
		if int(s["spawn_tick"]) > 0 else ""
	lines.append("startup %d | active %d | recovery %d | total %d%s" % [
		s["startup"], s["active"], s["recovery"], s["total"], spawn_txt])
	lines.append("recovery no whiff %d (x%.2f)" % [
		int(s.get("whiff_recovery", s["recovery"])),
		float(s.get("whiff_multiplier", 1.0))])
	lines.append("orcamento combo defensor %d/%d custo %d dano x%.2f pushback x%.2f" % [
		int(s.get("combo_budget_meter", 0)),
		int(s.get("combo_budget_cap", 0)),
		int(s.get("combo_budget_cost", 0)),
		float(s.get("combo_budget_damage_factor", 1.0)),
		float(s.get("combo_budget_pushback_factor", 1.0))])
	var grupo_txt := String(s.get("cooldown_group", ""))
	lines.append("cooldown %df grupo %s gatilho %s restante %d%s" % [
		int(s.get("cooldown_frames", 0)),
		grupo_txt if grupo_txt != "" else "-",
		String(s.get("cooldown_start", "uso")),
		int(s.get("cooldown_remaining", 0)),
		" pendente" if bool(s.get("cooldown_pending", false)) else ""])
	var cond_txt := String(s.get("conditional_trigger", ""))
	lines.append("condicional gatilho %s usos %d/%d dano x%.2f launch %s whiffs %d" % [
		cond_txt if cond_txt != "" else "-",
		int(s.get("conditional_uses_left", 0)),
		int(s.get("conditional_uses", 0)),
		float(s.get("conditional_multiplier", 1.0)),
		"sim" if bool(s.get("conditional_launch", false)) else "nao",
		int(s.get("conditional_whiffs", 0))])
	var status_txt := String(s.get("status_id", ""))
	lines.append("status %s %df limpa-ao-acertar %s | defensor: %s" % [
		status_txt if status_txt != "" else "-",
		int(s.get("status_duration", 0)),
		"sim" if bool(s.get("status_clear_on_hit", true))
			else "nao",
		String(s.get("status_defender", "-"))])
	var armor_vs_txt := String(s.get("armor_vs", ""))
	lines.append("armadura janela %d-%df vs %s hits %d dano x%.2f atraso %df | defensor: %s" % [
		int(s.get("armor_start", 0)),
		int(s.get("armor_end", 0)),
		armor_vs_txt if armor_vs_txt != "" else "high,mid",
		int(s.get("armor_max_hits", 0)),
		float(s.get("armor_multiplier", 1.0)),
		int(s.get("armor_delay", 0)),
		String(s.get("armor_defender", "-"))])
	lines.append("hitstun/blockstun: %df" % s["hitstun_frames"])
	var adv_line := "vantagem hit %s | block %s" % [
		FrameDataScript.format_advantage(s["advantage_hit"]),
		FrameDataScript.format_advantage(s["advantage_block"])]
	if bool(s["measuring"]):
		adv_line += "  (medindo...)"
	elif String(s["advantage_source"]) != "":
		adv_line += "  (%s)" % s["advantage_source"]
	lines.append(adv_line)
	if String(s["note"]) != "":
		lines.append(String(s["note"]))
	return "\n".join(lines)
