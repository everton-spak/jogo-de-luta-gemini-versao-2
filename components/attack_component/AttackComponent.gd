class_name AttackComponent
extends Component

# Executor do ciclo startup → active → recovery dos golpes.
# Determinismo etapa 2: a duracao vem da contagem de frames dos .tres
# (startup/active/recovery), nao da animacao (que virou so exibicao).
# Dois contadores:
# - _frames: ticks do ciclo, congelado enquanto a carga bloqueia o
#   golpe (segurar o botao). Decide o launch (fim do startup).
# - _clock: relogio do golpe, avanca todo tick em que a animacao
#   avancaria: inclusive nos ticks de carga antes da animacao atingir
#   o charge_pause_frame, e congela com a animacao pausada pela carga
#   ou pelo freeze de viagem do joudan (_clock_paused). Decide o fim
#   do active/recovery. E essa separacao que reproduz tick a tick a
#   duracao antiga (animacao como relogio) com ou sem carga: segurar
#   1 tick atrasa o launch mas nao o fim; segurar ate pausar congela
#   os dois. Hitstop congela o Fighter, mas no tick em que expira o
#   sprite retoma e avanca 1 tick a mais que a FSM (ver
#   hitstop_resumed) — o relogio reproduz esse avanco.
# Composição: o State detém os DADOS (animation_name, hitbox_offset, damage, ...);
# o AttackComponent é UM nó compartilhado no Fighter que executa o ciclo e contém
# a LÓGICA DEFAULT dos hooks (default_* abaixo). Os hooks do State (_on_launch,
# _during_active, etc.) são forwards finos pra cá; estados folha sobrescrevem o
# hook que precisarem e o override vence o forward.

# Refs cacheadas
var hitbox: Component
var facing: Component

# Lifecycle state (válido entre begin/end)
# Tipado como Node pra evitar ciclo State ↔ AttackComponent no parser do GDScript.
# Em runtime sempre é um State; acessos a _state.xxx são duck-typed.
var _state: Node = null
var _frames: int = 0
var _clock: int = 0
var _launched: bool = false
var _active_ended: bool = false
var _recovered: bool = false
# Frame data efetivo do golpe rodando (variante close/far resolvida
# no begin). active/recovery base do .tres sao a variante far.
var _variant: String = ""
var _active_frames: int = 0
var _recovery_frames: int = 0
# Ultimo tick_blocked foi com a pausa de carga engajada (relogio
# congelado pela carga). Lido no hitstop_resumed.
var _charge_clock_paused: bool = false
# Hitstop expirou com o relogio pausado (carga/freeze): o play() do
# HitstopComponent despausava a animacao de vez, entao o relogio segue
# avancando apesar da pausa ate ela acabar (release/stop).
var _hitstop_clock_override: bool = false

func _on_initialized() -> void:
	hitbox = get_component("HitboxComponent")
	facing = get_component("FacingComponent")

# ==========================================
# API pública chamada pelo State (via AttackStateBase ou enter() custom)
# ==========================================

func begin(state) -> void:
	_state = state
	_frames = 0
	_clock = 0
	_launched = false
	_active_ended = false
	_recovered = false
	_variant = ""
	_charge_clock_paused = false
	_hitstop_clock_override = false
	_active_frames = state.active_frames
	_recovery_frames = state.recovery_frames
	if state.anim_close != "":
		var is_near = state.proximity and state.proximity.is_target_near
		_variant = "close" if is_near else "far"
		if is_near and state.active_frames_close > 0:
			_active_frames = state.active_frames_close
			_recovery_frames = state.recovery_frames_close

	state._apply_enter_velocity()
	state._select_and_play_animation()
	setup_hitbox(state)
	disable_hitbox()

# Retorna true quando o ciclo terminou. AttackStateBase ignora o retorno —
# a transição é emitida pelo hook _on_recovered() do próprio State.
func tick(delta: float) -> bool:
	if _state == null:
		return false
	_charge_clock_paused = false
	if not _state._clock_paused():
		_hitstop_clock_override = false
	_frames += 1

	# Fase 1: startup (launch pelo contador do ciclo, _frames)
	if not _launched:
		_state._during_startup(delta)
		_advance_clock()
		if _frames >= _state.startup_frames:
			_launched = true
			_state._on_launch()
		return false

	# Fase 2: active (fim pelo relogio do golpe, _clock). O hook roda
	# antes do avanco do relogio: e ele que engaja o freeze de viagem
	# do joudan no tick em que a pose pausa, e esse tick nao conta.
	if not _active_ended:
		_state._during_active(delta)
		_advance_clock()
		if _clock >= _state.startup_frames + _active_frames:
			_active_ended = true
			_state._on_active_end()
			if _recovery_frames == 0:
				_recovered = true
				_state._on_recovered()
				return true
		return false

	# Fase 3: recovery
	if not _recovered:
		_state._during_recovery(delta)
		_advance_clock()
		if _clock >= _state.startup_frames + _active_frames + _recovery_frames:
			_recovered = true
			_state._on_recovered()
			return true

	return false

# Tick em que a carga bloqueia o ciclo (botao segurado): _frames nao
# avanca (launch espera o release), mas o relogio avanca enquanto a
# animacao ainda nao pausou no charge_pause_frame — igual ao relogio
# antigo, que era a propria animacao. clock_advances vem do
# AttackStateBase (false quando a pausa de carga ja engajou).
func tick_blocked(clock_advances: bool) -> void:
	if _state == null:
		return
	_charge_clock_paused = not clock_advances
	if clock_advances or _hitstop_clock_override:
		_advance_clock()

# Fim do hitstop (ver State.hitstop_resumed): o sprite avanca 1 tick
# neste frame com a FSM ainda congelada, entao o relogio avanca junto.
# Se o relogio estava pausado (carga engajada ou freeze de viagem), o
# play() despausava a animacao de vez — o override mantem o relogio
# avancando ate a pausa acabar, igual a animacao fazia. Se a animacao
# ja tinha acabado quando o hitstop congelou a FSM (relogio no ultimo
# tick), o play() a reiniciava do zero e o golpe durava uma animacao
# inteira a mais, hitbox ativa incluida — o relogio reinicia junto.
func hitstop_resumed() -> void:
	if _state == null:
		return
	var total: int = _state.startup_frames + _active_frames + _recovery_frames
	if total > 0 and _clock >= total - 1:
		_clock = 1
	else:
		_clock += 1
	if _charge_clock_paused or _state._clock_paused():
		_hitstop_clock_override = true

func _advance_clock() -> void:
	if _hitstop_clock_override or not _state._clock_paused():
		_clock += 1

func end() -> void:
	disable_hitbox()
	_state = null

# Fase atual do ciclo do golpe ativo. "none" se não há golpe rodando (ou se o
# estado ativo não usa o AttackComponent — Shoryuken/projétil). Lido pelo
# CancelComponent pra restringir cancel por janela (startup/active/recovery).
func current_phase() -> String:
	if _state == null: return "none"
	if not _launched: return "startup"
	if not _active_ended: return "active"
	return "recovery"

# Leitura pro frame meter do treino (F11): estado do golpe rodando e
# frames decorridos do ciclo. Somente leitura, nao altera o ciclo.
func current_move_state() -> Node:
	return _state

func frames_elapsed() -> int:
	return _frames if _state != null else 0

# Relogio do golpe (congela na pausa de carga/viagem). E o frame que
# o painel F11 mostra contra startup+active+recovery do .tres.
func clock_elapsed() -> int:
	return _clock if _state != null else 0

# Frame data efetivo (variante close/far ja resolvida) pro painel.
func current_variant() -> String:
	return _variant

func current_active_frames() -> int:
	return _active_frames

func current_recovery_frames() -> int:
	return _recovery_frames

# ==========================================
# Lógica DEFAULT dos hooks do State.
# Chamados via forwards finos em State.gd (State._on_launch → default_on_launch).
# Recebem o state (`s`) como parâmetro pra ler dados/refs (duck-typed em runtime).
# Estados folha que sobrescrevem o hook no State nunca chegam aqui.
# ==========================================

func default_apply_enter_velocity(s) -> void:
	if s.fighter and s.stance_dim != "air":
		s.fighter.velocity = Vector2.ZERO

func default_select_and_play_animation(s) -> void:
	if s.anim_close != "":
		var is_near = s.proximity and s.proximity.is_target_near
		if is_near:
			s.hitbox_offset = s.offset_close
			s.hitbox_size = s.size_close
			if s.anim: s.anim.play(s.anim_close)
		else:
			s.hitbox_offset = s.offset_far
			s.hitbox_size = s.size_far
			if s.anim: s.anim.play(s.anim_far)
	elif s.animation_name != "":
		if s.anim: s.anim.play(s.animation_name)

func default_on_launch(_s) -> void:
	enable_hitbox()

func default_on_active_end(_s) -> void:
	disable_hitbox()

# Emite a transição via _resolve_recovery_state() VIRTUAL do state — assim um
# override (ex. ProjectileAttackState) é respeitado em vez do default abaixo.
func default_on_recovered(s) -> void:
	s.transition_requested.emit(s._resolve_recovery_state(), {})

func default_resolve_recovery_state(s) -> String:
	if s.recovery_state != "":
		return s.recovery_state
	if s.stance_dim == "air":
		return "FallState"
	if s.stance_dim == "crouch":
		return "CrouchState"
	return "IdleState"

# ==========================================
# Hitbox helpers — públicos pra fluxos custom (Shoryuken)
# ==========================================

func setup_hitbox(state) -> void:
	if not hitbox: return
	var f_dir = facing.current_facing if facing else 1.0
	hitbox.damage = state.damage
	hitbox.hitstun_duration = state.hitstun
	hitbox.knockback_force = Vector2(state.knockback.x * f_dir, state.knockback.y)
	hitbox.attack_level = state.attack_level
	# Fase E: estados de agarrão ligam is_throw (antes nunca era setado e o
	# ThrowHurtbox nunca recebia o grab).
	hitbox.is_throw = state.type_dim in ["super_throw", "throw", "grab"]
	if hitbox.area_2d:
		hitbox.area_2d.position = Vector2(state.hitbox_offset.x * f_dir, state.hitbox_offset.y)
	if hitbox.collision_shape:
		if hitbox.collision_shape.shape is RectangleShape2D:
			if not hitbox.collision_shape.shape.resource_local_to_scene:
				hitbox.collision_shape.shape = hitbox.collision_shape.shape.duplicate()
				hitbox.collision_shape.shape.resource_local_to_scene = true
			hitbox.collision_shape.shape.size = state.hitbox_size
		hitbox.collision_shape.debug_color = Color(1.0, 0.0, 0.0, 0.4)

func enable_hitbox() -> void:
	if hitbox: hitbox.enable_box()

func disable_hitbox() -> void:
	if hitbox: hitbox.disable_box()

# Escala dano e tamanho da hitbox a partir dos valores BASE do state.
# Idempotente — chamar duas vezes não acumula (sempre lê state.damage / state.hitbox_size
# como base, não o valor atual da hitbox).
# Skip se _state é null (caso de Hadoukens que não chamam begin — eles escalam
# diretamente o projétil em vez da hitbox do fighter).
func apply_multiplier(mult: float) -> void:
	if not hitbox or not _state or mult == 1.0: return
	hitbox.damage = int(_state.damage * mult)
	if hitbox.collision_shape and hitbox.collision_shape.shape is RectangleShape2D:
		hitbox.collision_shape.shape.size = _state.hitbox_size * mult
