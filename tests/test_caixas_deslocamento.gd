extends SceneTree
# Correcao dos deslocamentos obvios das hitboxes (2026-12-22), a partir
# da auditoria das caixas do Fire Ken (Ken.air) convertidas para pixels
# do jogo. So o centro Y mudou: tamanho e borda de alcance (centro X +
# largura/2) sao os mesmos de antes, sem pacote de alcance do sprite.
# - Aereos estavam 88-153px abaixo do membro: centro Y sobe para o
#   centro da caixa de referencia.
# - Agachados estavam 78-90px acima do pe/perna: centro Y desce.
# Os centros da auditoria incluiam o deslocamento de exibicao do
# sprite por postura (+61,75 agachado, +22,75 aereo). Aplicar esse
# deslocamento tambem na hitbox (que e relativa a origem do lutador)
# punha os chutes agachados abaixo do chao, sem sobrepor hurtbox
# nenhuma de oponente no chao, e a matriz seed 12345 foi a Balanced
# 97,5% (39-1). Por isso os valores abaixo sao os centros da
# auditoria menos o deslocamento de postura: a caixa acompanha o
# membro nas coordenadas de gameplay, com o pe no chao.
# - HP agachado e LP aereo usavam a caixa generica do MoveData
#   (78,-104) 65x52; ganharam caixa propria. O HP agachado tem duas
#   fases na referencia (frente e upper) e o jogo tem uma caixa so:
#   o centro (78,-130) fica entre as fases, tocando as duas, com o
#   mesmo tamanho e a mesma borda da generica.
# Rode: godot --headless --path . --script res://tests/test_caixas_deslocamento.gd

var falhas := 0
var total := 0

# golpe: [offset esperado, tamanho esperado, borda de alcance antiga]
const CAIXAS := {
	"air_heavy_punch": [Vector2(123, -143), Vector2(136, 50), 191.0],
	"air_light_kick": [Vector2(73, -134), Vector2(75, 227), 110.5],
	"air_heavy_kick": [Vector2(115, -63), Vector2(125, 91), 177.5],
	"crouch_light_kick": [Vector2(157, 110), Vector2(114, 40), 214.0],
	"crouch_heavy_kick": [Vector2(154, 99.25), Vector2(125, 61.5), 216.5],
	"air_light_punch": [Vector2(98, -60), Vector2(64, 91), 130.0],
	"crouch_heavy_punch": [Vector2(137, -134), Vector2(47, 95), 160.5],
}
const GENERICA_OFFSET := Vector2(78, -104)
const GENERICA_SIZE := Vector2(65, 52)

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func _init() -> void:
	for golpe in CAIXAS:
		var dados = load("res://data/moves/%s.tres" % golpe)
		check(dados != null, "%s: .tres carrega" % golpe)
		if dados == null:
			continue
		var esperado: Array = CAIXAS[golpe]
		check(dados.hitbox_offset == esperado[0],
			"%s: offset %s" % [golpe, esperado[0]])
		check(dados.hitbox_size == esperado[1],
			"%s: tamanho %s" % [golpe, esperado[1]])
		var borda: float = dados.hitbox_offset.x + dados.hitbox_size.x / 2.0
		check(is_equal_approx(borda, esperado[2]),
			"%s: borda de alcance (%.1f)" % [golpe, borda])
	for golpe in ["air_light_punch", "crouch_heavy_punch"]:
		var dados = load("res://data/moves/%s.tres" % golpe)
		check(not (dados.hitbox_offset == GENERICA_OFFSET
			and dados.hitbox_size == GENERICA_SIZE),
			"%s: nao usa mais a caixa generica do MoveData" % golpe)
	# Chutes agachados tem que sobrepor a hurtbox de quem esta no chao
	# (stand/crouch terminam em y=130 na origem do defensor).
	for golpe in ["crouch_light_kick", "crouch_heavy_kick"]:
		var dados = load("res://data/moves/%s.tres" % golpe)
		var topo: float = dados.hitbox_offset.y - dados.hitbox_size.y / 2.0
		check(topo < 130.0,
			"%s: caixa sobrepoe hurtbox no chao (topo %.1f < 130)" % [golpe, topo])
	print("TESTE CAIXAS DESLOCAMENTO: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
