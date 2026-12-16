class_name SimClock
extends RefCounted

# Relogio virtual opcional para simulacao headless (harness de
# balanceamento IA x IA e fuzz de inputs, ideia do Iron Verdict).
#
# No jogo normal ele fica desligado e now_msec() le o relogio real,
# exatamente como Time.get_ticks_msec() fazia: nenhum comportamento
# muda. No harness, o relogio virtual e ligado e avancado 1/60s por
# frame de fisica, entao as janelas em milissegundos do input (delay
# de normal, motion, charge grace, regen de guard/stun) enxergam o
# tempo do jogo mesmo rodando com --fixed-fps muito mais rapido que
# o tempo real. Isso torna a simulacao reproduzivel com seed fixa.

static var _virtual_enabled: bool = false
static var _virtual_msec: float = 0.0

static func now_msec() -> int:
	if _virtual_enabled:
		return int(_virtual_msec)
	return Time.get_ticks_msec()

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
