extends SceneTree
# Fase 5 das caixas (2026-12-22): hurtbox por postura alinhada a
# referencia visual convertida, desacoplada do corpo/pushbox (chao,
# parede e empurrao nao mudam). Conversao: centros da auditoria sem o
# deslocamento visual de postura (+61,75 agachado, +22,75 aereo),
# centro x=0 simetrico (referencia tinha x=8, que quebraria o
# espelho) e fundo limitado ao chao (y=130 na origem do lutador):
# - em pe: referencia (8,-15) 128x338, y -184..153 -> largura atual
#   mantida (fase 4) 125, topo -184, fundo 130: centro (0,-27) 125x314.
# - agachado: referencia convertida (7,47.25) 125x230, y -67.75..162.25
#   -> topo -67.75, fundo 130: centro (0,31.125) 125x197.75.
# - aereo: referencia convertida (8,-89.75) 144x265 -> centro
#   (0,-89.75) 144x265, sem limite de chao no ar.
# Hurtbox acompanhando membro estendido continua fora.
# Rode: godot --headless --path . --script res://tests/test_caixas_fase5.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func sobrepoe_y(a_centro: float, a_altura: float, b_centro: float, b_altura: float) -> bool:
	return a_centro - a_altura / 2.0 < b_centro + b_altura / 2.0 \
		and b_centro - b_altura / 2.0 < a_centro + a_altura / 2.0

func _init() -> void:
	var cena = load("res://scenes/player.tscn")
	check(cena != null, "player.tscn carrega")
	if cena == null:
		quit(1)
		return
	var lutador = cena.instantiate()
	var postura = lutador.get_node_or_null("Component/PostureComponent")
	check(postura != null, "PostureComponent existe na cena")
	if postura == null:
		quit(1)
		return
	# Valores travados da fase 5.
	check(postura.hurt_stand_size == Vector2(125, 314)
		and postura.hurt_stand_pos == Vector2(0, -27),
		"hurtbox em pe (0,-27) 125x314")
	check(postura.hurt_crouch_size == Vector2(125, 197.75)
		and postura.hurt_crouch_pos == Vector2(0, 31.125),
		"hurtbox agachada (0,31.125) 125x197.75")
	check(postura.hurt_air_size == Vector2(144, 265)
		and postura.hurt_air_pos == Vector2(0, -89.75),
		"hurtbox aerea (0,-89.75) 144x265")
	# Fase 4: largura em pe preservada e corpo/pushbox intacto.
	check(postura.hurt_stand_size.x == 125.0, "largura em pe preservada (125)")
	check(postura.stand_size == Vector2(125, 305.5)
		and postura.stand_pos == Vector2(0, -22.75)
		and postura.crouch_size == Vector2(125, 182)
		and postura.crouch_pos == Vector2(0, 39)
		and postura.air_size == Vector2(104, 260)
		and postura.air_pos == Vector2(0, 0),
		"corpo/pushbox por postura intacto")
	# Fundo no chao, sem afundar.
	check(is_equal_approx(postura.hurt_stand_pos.y + postura.hurt_stand_size.y / 2.0, 130.0),
		"hurtbox em pe termina no chao (y=130)")
	check(is_equal_approx(postura.hurt_crouch_pos.y + postura.hurt_crouch_size.y / 2.0, 130.0),
		"hurtbox agachada termina no chao (y=130)")
	# Sweep e LK agachado acertam oponente em pe e agachado.
	for golpe in ["crouch_light_kick", "crouch_heavy_kick"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(d != null and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
			postura.hurt_stand_pos.y, postura.hurt_stand_size.y),
			"%s sobrepoe hurtbox em pe" % golpe)
		check(d != null and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
			postura.hurt_crouch_pos.y, postura.hurt_crouch_size.y),
			"%s sobrepoe hurtbox agachada" % golpe)
	# Jump-in: atacante 50px acima da origem do defensor ainda acerta
	# quem esta em pe, mas nao quem esta agachado (como na fase 1).
	for golpe in ["air_heavy_punch", "air_light_kick"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(d != null and sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
			postura.hurt_stand_pos.y, postura.hurt_stand_size.y),
			"%s a +50px acerta defensor em pe" % golpe)
		check(d != null and not sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
			postura.hurt_crouch_pos.y, postura.hurt_crouch_size.y),
			"%s a +50px nao acerta defensor agachado" % golpe)
	# Fase 4: divekick e throw intactos.
	var dive = load("res://data/moves/air_divekick_light.tres")
	check(dive != null and dive.hitbox_offset == Vector2(78, 65)
		and dive.hitbox_size == Vector2(90, 75), "divekick leve intacto")
	var throw_d = load("res://data/moves/normal_throw.tres")
	check(throw_d != null and throw_d.hitbox_offset == Vector2(60, -80)
		and throw_d.hitbox_size == Vector2(50, 50), "throw intacto")
	lutador.free()
	print("TESTE CAIXAS FASE 5: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
