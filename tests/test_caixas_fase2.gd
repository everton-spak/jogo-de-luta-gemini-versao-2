extends SceneTree
# Fase 2 das caixas (2026-12-22): normais em pe com centro Y e altura
# da caixa de referencia convertida, mantendo largura e borda direita
# de alcance atuais (leitura visual sem buff de alcance). HP perto tem
# duas fases na referencia (frente e upper) e uma caixa so no jogo: o
# centro -136 com altura 98 toca as duas fases.
# Rode: godot --headless --path . --script res://tests/test_caixas_fase2.gd

var falhas := 0
var total := 0

# golpe: [offset_close, size_close, borda_close, offset_far, size_far, borda_far]
const CAIXAS := {
	"stand_light_punch": [Vector2(70, -108), Vector2(45, 114), 92.5,
		Vector2(90, -116), Vector2(60, 54), 120.0],
	"stand_heavy_punch": [Vector2(78, -136), Vector2(70, 98), 113.0,
		Vector2(105, -127), Vector2(85, 82), 147.5],
	"stand_light_kick": [Vector2(75, 27), Vector2(65, 82), 107.5,
		Vector2(98, 19), Vector2(85, 79), 140.5],
	"stand_heavy_kick": [Vector2(82, -61), Vector2(75, 158), 119.5,
		Vector2(115, -42), Vector2(95, 120), 162.5],
}

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func _init() -> void:
	for golpe in CAIXAS:
		var dados = load("res://data/moves/%s.tres" % golpe)
		var e: Array = CAIXAS[golpe]
		check(dados != null and dados.offset_close == e[0]
			and dados.size_close == e[1],
			"%s perto: caixa %s %s" % [golpe, e[0], e[1]])
		check(dados != null and dados.offset_far == e[3]
			and dados.size_far == e[4],
			"%s longe: caixa %s %s" % [golpe, e[3], e[4]])
		if dados != null:
			check(is_equal_approx(dados.offset_close.x + dados.size_close.x / 2.0, e[2])
				and is_equal_approx(dados.offset_far.x + dados.size_far.x / 2.0, e[5]),
				"%s: bordas de alcance preservadas (%.1f/%.1f)" % [golpe, e[2], e[5]])
	print("TESTE CAIXAS FASE2: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
