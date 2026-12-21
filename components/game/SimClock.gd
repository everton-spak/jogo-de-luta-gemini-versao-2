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

const TICKS_PER_SEC := 60.0

static var _virtual_enabled: bool = false
static var _virtual_msec: float = 0.0

static func frame() -> int:
	if _virtual_enabled:
		return int(_virtual_msec * TICKS_PER_SEC / 1000.0)
	return Engine.get_physics_frames()

static func now_msec() -> int:
	if _virtual_enabled:
		return int(_virtual_msec)
	return int(Engine.get_physics_frames() * 1000.0 / TICKS_PER_SEC)

static func enable_virtual(start_msec: int = 0) -> void:
	_virtual_enabled = true
	_virtual_msec = float(start_msec)

static func disable_virtual() -> void:
	_virtual_enabled = false
	_virtual_msec = 0.0

static func is_virtual() -> bool:
	return _virtual_enabled

static func advance(delta_sec: float) -> void:
	if _virtual_enabled:
		_virtual_msec += delta_sec * 1000.0
