class_name FrameData
extends RefCounted

# Calculos puros do frame meter / painel de frame data do treino (F11),
# ideia vinda do SF3comp. Sem estado e sem tocar em gameplay: so converte
# os numeros que ja existem (MoveData .tres + tempos medidos) em frames.
#
# Convencoes (60 fps de fisica):
# - hitstun/blockstun vivem em segundos no .tres; em frames e round(s*60).
#   Neste jogo blockstun usa o MESMO valor do hitstun (BlockState le
#   hit_data["hitstun"]), entao vantagem on hit e on block so diferem
#   pelo momento do contato / pela medicao, nao por um numero separado.
# - Vantagem teorica: stun_frames - frames que o atacante ainda fica
#   ocupado DEPOIS do frame de contato. Se o golpe tem total T frames e
#   conecta no frame C (1-indexado, contado do inicio do golpe), restam
#   T - C frames de ocupacao apos o contato.
# - Vantagem medida: frame em que o defensor volta a agir menos frame em
#   que o atacante volta a agir. Desde a etapa 2 do determinismo os
#   .tres trazem active/recovery reais (a contagem e o relogio do
#   golpe), entao a vantagem teorica fecha; a medida continua sendo a
#   confirmacao na pratica. O hitstop congela os dois lutadores pelo
#   mesmo tempo, logo cancela na diferenca.

const FPS := 60.0

static func stun_frames(stun_sec: float) -> int:
	return int(round(maxf(stun_sec, 0.0) * FPS))

static func total_frames(startup: int, active: int, recovery: int) -> int:
	return maxi(startup, 0) + maxi(active, 0) + maxi(recovery, 0)

# True quando o .tres define o ciclo em frames. Recovery 0 e legitimo
# (hitbox ativa ate o ultimo frame); active 0 = sem frame data.
static func has_explicit_total(active: int, recovery: int) -> bool:
	return active > 0 and recovery >= 0

static func theoretical_advantage(stun_sec: float, total: int, contact_frame: int) -> int:
	var remaining := maxi(total - contact_frame, 0)
	return stun_frames(stun_sec) - remaining

static func measured_advantage(attacker_free_frame: int, defender_free_frame: int) -> int:
	return defender_free_frame - attacker_free_frame

# Fase de um frame 1-indexado do golpe pelo ciclo explicito do .tres.
static func phase_at(frame: int, startup: int, active: int, recovery: int) -> String:
	if frame <= 0:
		return "none"
	if frame <= startup:
		return "startup"
	if frame <= startup + active:
		return "active"
	if frame <= startup + active + recovery:
		return "recovery"
	return "done"

static func format_advantage(value) -> String:
	if value == null:
		return "--"
	var v := int(value)
	return "+%d" % v if v > 0 else str(v)
