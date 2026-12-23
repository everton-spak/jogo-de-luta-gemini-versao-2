extends SceneTree
# Fase 3 das caixas (2026-12-22): pacote de alcance da referencia nos
# normais (em pe no test_caixas_fase2; agachados/aereos aqui) junto da
# janela ativa curta a partir dos ticks ativos da referencia (medido
# x1/x2/x4 e minimo; publicado x4, o mais perto da faixa), total do
# golpe preservado (startup 3 + active + recovery = total antigo).
# Centros agachados/aereos ja sem o deslocamento visual de postura.
# LP aereo: na referencia a caixa existe em loop ate pousar; aqui fica
# ativa 12f como compromisso documentado. Fase 4: divekick e throw
# nao mudam.
# Rode: godot --headless --path . --script res://tests/test_caixas_fase3.gd

var falhas := 0
var total := 0

# golpe: [offset, tamanho, active, total]
const CAIXAS := {
	"crouch_light_punch": [Vector2(132, -20), Vector2(92, 63), 4, 25],
	"crouch_heavy_punch": [Vector2(137, -134), Vector2(47, 95), 24, 38],
	"crouch_light_kick": [Vector2(157, 110), Vector2(114, 40), 8, 31],
	"crouch_heavy_kick": [Vector2(154, 99.25), Vector2(125, 61.5), 12, 55],
	"air_light_punch": [Vector2(98, -60), Vector2(64, 91), 12, 43],
	"air_heavy_punch": [Vector2(123, -143), Vector2(136, 50), 8, 49],
	"air_light_kick": [Vector2(73, -134), Vector2(75, 227), 12, 62],
	"air_heavy_kick": [Vector2(115, -63), Vector2(125, 91), 12, 49],
}
# golpe em pe: [active_close, total_close, active_far, total_far]
const ATIVOS_PE := {
	"stand_light_punch": [12, 36, 12, 31],
	"stand_heavy_punch": [12, 37, 8, 38],
	"stand_light_kick": [4, 43, 28, 43],
	"stand_heavy_kick": [12, 43, 8, 62],
}

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func _init() -> void:
	for golpe in CAIXAS:
		var d = load("res://data/moves/%s.tres" % golpe)
		var e: Array = CAIXAS[golpe]
		check(d != null and d.hitbox_offset == e[0] and d.hitbox_size == e[1],
			"%s: caixa da referencia %s %s" % [golpe, e[0], e[1]])
		check(d != null and d.active_frames == e[2]
			and d.startup_frames + d.active_frames + d.recovery_frames == e[3],
			"%s: active %df, total preservado %df" % [golpe, e[2], e[3]])
	for golpe in ATIVOS_PE:
		var d = load("res://data/moves/%s.tres" % golpe)
		var e: Array = ATIVOS_PE[golpe]
		check(d != null and d.active_frames_close == e[0]
			and d.startup_frames + d.active_frames_close + d.recovery_frames_close == e[1]
			and d.active_frames == e[2]
			and d.startup_frames + d.active_frames + d.recovery_frames == e[3],
			"%s: active perto/longe %d/%df, totais preservados" % [golpe, e[0], e[2]])
	# Fase 4: divekick e throw intactos.
	var dk = load("res://data/moves/air_divekick_light.tres")
	check(dk != null and dk.hitbox_offset == Vector2(78, 65)
		and dk.hitbox_size == Vector2(90, 75), "divekick leve intacto (fase 4)")
	var th = load("res://data/moves/normal_throw.tres")
	check(th != null, "normal_throw carrega (fase 4)")
	print("TESTE CAIXAS FASE3: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
