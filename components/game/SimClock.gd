class_name SimClock
extends RefCounted

# Relogio da simulacao em frames (determinismo etapa 1, ideia do
# DARKLINGS aprovada pelo Everton em 2026-12-21).
#
# No jogo normal, now_msec() deriva do contador de frames de fisica
# da engine (60 ticks/s): milissegundos = frame * 1000/60, sem ler o
# relogio de parede. As janelas em milissegundos do input (motion,
# charge, debounce, regen de guard/stun) mantem as mesmas duracoes,
# mas agora contam tempo de simulacao: monitor de 144Hz, queda de
# frame ou maquina lenta nao mudam o resultado, e inputs gravados
# de uma partida real reproduzem na re-simulacao.
#
# No harness headless, o relogio virtual continua existindo: ligado
# com enable_virtual() e avancado 1/60s por frame pela ferramenta,
# pra mesma seed reproduzir a mesma partida rodando --fixed-fps.
#
# Etapa 3 (snapshot/restauracao): capture_state/restore_state
# fotografam e voltam o relogio. No modo normal o contador da
# engine nao volta, entao a restauracao aplica um offset: os
# timestamps guardados no buffer de input (msec) voltam a bater
# com o instante fotografado e o relogio segue dali. Offset zero
# = comportamento historico, sem nenhuma mudanca.

const TICKS_PER_SEC := 60.0

static var _virtual_enabled: bool = false
static var _virtual_msec: float = 0.0
static var _offset_msec: float = 0.0

static func frame() -> int:
	if _virtual_enabled:
		return int(_virtual_msec * TICKS_PER_SEC / 1000.0)
	return Engine.get_physics_frames() \
		+ int(round(_offset_msec * TICKS_PER_SEC / 1000.0))

static func now_msec() -> int:
	if _virtual_enabled:
		return int(_virtual_msec)
	return int(Engine.get_physics_frames() * 1000.0 / TICKS_PER_SEC
		+ _offset_msec)

# float: a sessao de rollback (etapa 5) reposiciona o relogio
# virtual no msec fracionario exato do frame restaurado; int
# truncaria a fracao e os timestamps de input andariam 1ms.
static func enable_virtual(start_msec: float = 0.0) -> void:
	_virtual_enabled = true
	_virtual_msec = start_msec

static func disable_virtual() -> void:
	_virtual_enabled = false
	_virtual_msec = 0.0
	_offset_msec = 0.0

static func is_virtual() -> bool:
	return _virtual_enabled

static func advance(delta_sec: float) -> void:
	if _virtual_enabled:
		_virtual_msec += delta_sec * 1000.0

# Fotografia do relogio pro snapshot da etapa 3: modo, msec atual
# (com a fracao do virtual, pra nao perder o resto do tick) e frame.
static func capture_state() -> Dictionary:
	return {
		"virtual": _virtual_enabled,
		"msec": _virtual_msec if _virtual_enabled else float(now_msec()),
		"frame": frame(),
	}

static func restore_state(state: Dictionary) -> void:
	if bool(state.get("virtual", false)):
		_virtual_enabled = true
		_virtual_msec = float(state.get("msec", 0.0))
		_offset_msec = 0.0
	else:
		_virtual_enabled = false
		_virtual_msec = 0.0
		_offset_msec = float(state.get("msec", 0.0)) \
			- Engine.get_physics_frames() * 1000.0 / TICKS_PER_SEC
