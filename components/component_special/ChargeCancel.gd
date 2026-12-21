class_name SpecialMechanicComponent
extends Component

# Dono das mecânicas de motion move (charge + macro-cancel). Contém:
#   1. Tabela MACRO_CANCELS — regras de "botão segurado + botão complementar"
#   2. Classificação de tiers (normal/strong/super) por tempo de carga
#   3. Orquestração da CHARGE PHASE (tick_charge/reset_charge/charging_button_for)
#      + o estado da carga ativa (_is_charging, _charge_blocked, charge_multiplier).
#      Movido do State.gd — o State agora só delega via _tick_charge/_check_macro/etc.
#   4. Disparo do MACRO-CANCEL (process_macro → hybrid_dash / special_throw)
#
# Delega o que é de outro componente: tempo de botão segurado → ChargeTrackerComponent;
# botões simultâneos → SimultaneousInterpreterComponent; scaling da hitbox →
# AttackComponent.apply_multiplier; pulse de carga → VfxComponent.

# Regras de macro-cancel: "botão segurado" → {"complementar apertado": "resultado"}.
# Disparado quando charging_btn está sendo segurado AGORA e complement_btn foi
# pressionado NESTE frame (just_pressed). Não é a mesma coisa que "simultâneo
# dentro de uma janela" — esse caso usa SimultaneousInterpreterComponent.
const MACRO_CANCELS := {
	"punch_light": {
		"kick_light": "hybrid_dash"
	},
	"kick_light": {
		"punch_light": "hybrid_dash",
		"punch_heavy": "special_throw"
	},
	"punch_heavy": {
		"kick_light": "special_throw"
	}
}

@export_group("Tiers da Carga")
# Limiares em ms (alinhado com a unidade do ChargeTrackerComponent).
# min_charge_msec = quanto tempo o tier NORMAL dura (jogador ainda pode soltar
# pra hadouken normal sem scaling). 1200ms (~72 frames) dá MUITO tempo de
# leitura do azul antes do strong; ajuste no Inspector se quiser mais curto.
@export var min_charge_msec: float = 1200.0
# max_charge_msec = quando o STRONG vira super. 3000ms total (1200ms normal +
# 1800ms strong) deixa cada fase com bastante tempo de leitura.
@export var max_charge_msec: float = 3000.0
@export var normal_multiplier: float = 1.0
@export var strong_multiplier: float = 1.5
@export var super_multiplier: float = 2.5

# Ritmo do pulse VFX — TODOS tiers piscam no mesmo ritmo do super (vermelho):
# blink rápido e curto. A única diferença entre tiers é a COR.
const PULSE_INTERVAL_BY_TIER := {
	"normal": 15, # ~250ms entre pulses (60fps)
	"strong": 15,
	"super": 15,
}
const PULSE_FADE_BY_TIER := {
	"normal": 0.25,
	"strong": 0.25,
	"super": 0.25,
}

var input: Component
var charge_tracker: ChargeTrackerComponent
var history: InputHistoryComponent

# ==========================================
# Estado de charge (uma carga ativa por vez no fighter).
# Movido do State.gd — o State agora só delega via _tick_charge/_check_macro/etc.
# ==========================================
var _is_charging: bool = false
# Multiplier capturado no release. Lido pelo State via getter (_charge_multiplier).
var charge_multiplier: float = 1.0
# Velocity salva ao começar o charge — restaurada ao soltar (trava o avanço).
var _pre_charge_velocity: Vector2 = Vector2.ZERO
# Marca lifecycle bloqueado por hold (pode ser antes da anim atingir charge_pause_frame).
var _charge_blocked: bool = false
# Carga ja encerrada neste golpe: apos o primeiro release, reaperto do
# mesmo botao so rearma o BRILHO visual (efeito aprovado pelo Everton),
# sem congelar velocidade, sem postura agachada e sem mudar dano.
# Antes, reaperto reativava a carga: mash no shoryuken congelava o
# deslize no chao (LP 195px -> 42px) e matava a subida no ar.
var _charge_consumed: bool = false
var _repress_was_held: bool = false
# Contador de brilhos de reaperto neste golpe (testes/leitura).
var repress_pulse_count: int = 0
# Último tier pulsado — força pulse imediato em transição de tier.
var _last_pulse_tier: String = ""

func _on_initialized() -> void:
	input = get_component("InputComponent")
	charge_tracker = get_component("ChargeTrackerComponent") as ChargeTrackerComponent
	history = get_component("InputHistoryComponent") as InputHistoryComponent

# Retorna {"macro": "hybrid_dash", "complement": "kick_light"} no acerto, ou {} no vazio.
# Self-contained: exige que charging_btn esteja sendo segurado AGORA e que
# o complemento tenha sido pressionado NESTE frame (is_action_just_pressed).
# O caller é responsável por consumir o complement do buffer pra não duplicar input.
func check_macro(charging_btn: String) -> Dictionary:
	if not input: return {}
	if not MACRO_CANCELS.has(charging_btn): return {}
	if not input.is_action_pressed(charging_btn): return {}

	var possible_cancels = MACRO_CANCELS[charging_btn]
	for complement_btn in possible_cancels:
		if input.is_action_just_pressed(complement_btn):
			return {"macro": possible_cancels[complement_btn], "complement": complement_btn}
	return {}

# Classifica a carga acumulada de um botão em tiers normal/strong/super.
# Lê o tempo direto do ChargeTrackerComponent. Caller normalmente chama isto
# após is_action_just_released(btn) pra avaliar o que sai no release.
func classify_charge(btn: String) -> Dictionary:
	var t := 0.0
	if charge_tracker:
		t = charge_tracker.get_button_charge_time(btn)

	if t >= max_charge_msec:
		return {"status": "super", "multiplier": super_multiplier, "time_msec": t}
	if t >= min_charge_msec:
		return {"status": "strong", "multiplier": strong_multiplier, "time_msec": t}
	return {"status": "normal", "multiplier": normal_multiplier, "time_msec": t}

# ==========================================
# Charge phase (motion moves)
# Recebe o `state` (State node) e opera sobre ele. Antes vivia no State.gd.
# ==========================================

# Reseta o estado de charge no início do golpe. Chamar no enter() do state.
func reset_charge() -> void:
	_is_charging = false
	charge_multiplier = 1.0
	_pre_charge_velocity = Vector2.ZERO
	_charge_blocked = false
	_charge_consumed = false
	_repress_was_held = false
	repress_pulse_count = 0
	_last_pulse_tier = ""

# Inferência do botão de carga a partir das dimensões do golpe.
# Hadouken/Shoryuken → punch_*; Tatsumaki/Joudan → kick_*.
func charging_button_for(state) -> String:
	var prefix := ""
	if state.type_dim == "hadouken" or state.type_dim == "shoryuken":
		prefix = "punch"
	elif state.type_dim == "tatsumaki" or state.type_dim == "joudan":
		prefix = "kick"
	if prefix == "" or (state.strength_dim != "light" and state.strength_dim != "heavy"):
		return ""
	return prefix + "_" + state.strength_dim

# True quando a pausa de carga ja engajou (animacao pausada no
# charge_pause_frame). Antes disso o botao segurado bloqueia o ciclo
# mas a animacao ainda avanca ate o frame de pausa — o relogio de
# frames do golpe (etapa 2) acompanha essa diferenca.
func charge_anim_paused() -> bool:
	return _is_charging

# Processa a fase de charge. Retorna `true` se o state está pausado (caller deve
# pular sua própria física neste frame).
func tick_charge(state, charging_btn: String) -> bool:
	if _charge_consumed:
		# Reaperto pos-release: so brilho. Borda de subida do mesmo botao
		# dispara o pulse da carga; nenhum efeito fisico ou de dano.
		var held_now: bool = input != null and input.is_action_pressed(charging_btn)
		if held_now and not _repress_was_held:
			repress_pulse_count += 1
			if state.vfx:
				var tier := "normal"
				if charge_multiplier >= super_multiplier:
					tier = "super"
				elif charge_multiplier > normal_multiplier:
					tier = "strong"
				state.vfx.play_charge_pulse(tier, float(PULSE_FADE_BY_TIER.get(tier, 0.25)))
		_repress_was_held = held_now
		return false
	if state.charge_pause_frame < 0 or not state.anim:
		return false

	var is_held: bool = false
	if input != null:
		is_held = input.is_action_pressed(charging_btn)

	# Botão segurado: bloqueia o lifecycle imediatamente (mesmo antes da anim
	# atingir o pause_frame) pra _on_launch não disparar cedo.
	if is_held:
		if not _charge_blocked:
			_charge_blocked = true
			if state.fighter:
				_pre_charge_velocity = state.fighter.velocity
		if state.fighter:
			state.fighter.velocity = Vector2.ZERO

		# Engaja pela contagem (charge_pause_tick do .tres), nao pelo
		# frame do sprite: determinismo etapa 2.
		if not _is_charging and state.charge_clock_frames() >= state.charge_pause_tick:
			_is_charging = true
			state.anim.pause()

		# Pulse TIER-AWARE: ritmo + fade variam pelo tier atual.
		# Normal: pulses lentos e visíveis (a "primeira cor" dura mais). Super: rápido e urgente.
		# Pulse imediato em transição de tier pra feedback claro de "subi de faixa".
		if _is_charging and state.vfx:
			var pulse_data: Dictionary = classify_charge(charging_btn)
			var tier_status: String = str(pulse_data.get("status", "normal"))
			var interval: int = int(PULSE_INTERVAL_BY_TIER.get(tier_status, 30))
			var fade_duration: float = float(PULSE_FADE_BY_TIER.get(tier_status, 0.45))
			if tier_status != _last_pulse_tier or state.state_frames % interval == 0:
				_last_pulse_tier = tier_status
				state.vfx.play_charge_pulse(tier_status, fade_duration)
		return true

	# Botão NÃO segurado.
	if not _charge_blocked:
		return false

	# Botão soltou após bloquear — restaura cor + velocity, captura multiplier.
	if state.vfx:
		state.vfx.clear_charge_pulse()
	if state.fighter:
		state.fighter.velocity = _pre_charge_velocity

	# Captura o tier ANTES do ChargeTracker zerar.
	var classification: Dictionary = classify_charge(charging_btn)
	charge_multiplier = float(classification.get("multiplier", 1.0))

	if state.attack and charge_multiplier > 1.0:
		state.attack.apply_multiplier(charge_multiplier)

	_is_charging = false
	_charge_blocked = false
	_charge_consumed = true
	_repress_was_held = false
	state.anim.resume()
	return false

# Processa o macro-cancel. Retorna `true` se disparou (caller deve `return`).
func process_macro(state, charging_btn: String) -> bool:
	var result: Dictionary = check_macro(charging_btn)
	if result.is_empty():
		return false

	# Limpa modulate da carga antes de transicionar.
	if state.vfx:
		state.vfx.clear_charge_pulse()

	# Consume os dois botões pra evitar duplo-input após o cancel.
	var complement: String = result["complement"]
	if state.input_buffer and state.input_buffer.history:
		state.input_buffer.history.consume_all_action(complement)
		state.input_buffer.history.consume_all_action(charging_btn)

	var macro_name: String = result["macro"]
	match macro_name:
		"hybrid_dash":
			state.transition_requested.emit("HybridDashState", {})
		"special_throw":
			var is_near: bool = false
			if state.proximity != null:
				is_near = state.proximity.is_target_near
			if is_near:
				state.transition_requested.emit("SuperThrowState", {})
			else:
				state.transition_requested.emit(state._resolve_recovery_state(), {})
	return true
