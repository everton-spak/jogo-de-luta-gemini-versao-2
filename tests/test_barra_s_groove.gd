extends SceneTree
# Barra de energia estilo S-Groove no HUD (escolha do autor em
# 2026-12-23, pelos pontinhos que vao enchendo): 28 segmentos roxos
# acendem um a um com o meter real dos dois lados (P2 espelhado),
# parcial proporcional, cheia vira MAX destacado. So desenho: a
# mecanica do meter (charge HK+HP, custo do super) nao muda, e o
# super infinito com vida baixa do S original nao entrou.
# Rode: godot --headless --path . --script res://tests/test_barra_s_groove.gd

const FightHUDScript := preload("res://components/ui/FightHUD.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func buscar(no: Node, nome: String) -> Node:
	if no.name == nome:
		return no
	for filho in no.get_children():
		var achado := buscar(filho, nome)
		if achado:
			return achado
	return null

func rotulos(no: Node, saida: Array) -> void:
	if no is Label:
		saida.append((no as Label).text)
	for filho in no.get_children():
		rotulos(filho, saida)

func segmentos(painel: Node) -> Array:
	var segs: Array = []
	for i in range(FightHUDScript.METER_SEGMENTS):
		segs.append(buscar(painel, "Seg%02d" % i))
	return segs

func acesos(segs: Array, cor: Color) -> int:
	var n := 0
	for seg in segs:
		if seg and (seg as ColorRect).color == cor:
			n += 1
	return n

func _init() -> void:
	# --- Regra dos pontinhos (funcoes puras do HUD) ---
	check(FightHUDScript.METER_SEGMENTS == 28, "barra S tem 28 segmentos")
	check(FightHUDScript.meter_segments_lit(0.0) == 0, "vazia: nenhum segmento aceso")
	check(FightHUDScript.meter_segments_lit(0.5) == 14, "metade: 14 segmentos acesos")
	check(FightHUDScript.meter_segments_lit(0.96) == 26, "quase cheia: 26 segmentos acesos")
	check(FightHUDScript.meter_segments_lit(1.0) == 28, "cheia: 28 segmentos acesos")
	check(is_equal_approx(FightHUDScript.meter_segment_fill(0.36, 9), 1.0)
		and is_equal_approx(FightHUDScript.meter_segment_fill(0.36, 10), 0.08)
		and is_equal_approx(FightHUDScript.meter_segment_fill(0.36, 11), 0.0),
		"parcial proporcional: segmento da fronteira acende pela fracao")

	# --- Cena: HUD reflete o meter real dos dois lados ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 6:
		await physics_frame
	var painel_p1 := buscar(cena, "P1MeterSegments")
	var painel_p2 := buscar(cena, "P2MeterSegments")
	check(painel_p1 != null and painel_p2 != null, "paineis da barra S existem no HUD")
	if painel_p1 == null or painel_p2 == null:
		quit(1)
		return
	var segs_p1 := segmentos(painel_p1)
	var segs_p2 := segmentos(painel_p2)
	check(segs_p1.size() == 28 and segs_p2.size() == 28
		and segs_p1[0] != null and segs_p2[27] != null,
		"28 pontinhos de cada lado")
	check(is_equal_approx((painel_p1 as Control).global_position.x, 60.0)
		and is_equal_approx((painel_p2 as Control).global_position.x, 1440.0),
		"P1 a esquerda e P2 a direita no rodape")
	var textos: Array = []
	rotulos(cena, textos)
	check("S-GROOVE  POW" in textos and "POW  S-GROOVE" in textos,
		"rotulo POW/S legivel dos dois lados")

	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var meter_p1 = p1.get_component("MeterBar")
	var meter_p2 = p2.get_component("MeterBar")
	check(meter_p1 != null and meter_p2 != null, "MeterBar dos dois lutadores existe")
	if meter_p1 == null or meter_p2 == null:
		quit(1)
		return

	# Vazia: tudo apagado.
	meter_p1.current_value = 0.0
	meter_p1.add(0.001)
	meter_p1.subtract(0.001)
	check(acesos(segs_p1, FightHUDScript.METER_SEG_OFF) == 28,
		"P1 vazia: 28 pontinhos apagados")

	# Charge enche: somar meter acende segmentos da esquerda.
	meter_p1.add(meter_p1.max_value * 0.5)
	check(acesos(segs_p1, FightHUDScript.METER_SEG_ON) == 14
		and (segs_p1[0] as ColorRect).color == FightHUDScript.METER_SEG_ON
		and (segs_p1[27] as ColorRect).color == FightHUDScript.METER_SEG_OFF,
		"P1 metade: 14 acesos a partir da esquerda")

	# Quase cheia: parcial proporcional na fronteira.
	meter_p1.add(meter_p1.max_value * 0.46)
	var fronteira := (segs_p1[26] as ColorRect).color
	check(acesos(segs_p1, FightHUDScript.METER_SEG_ON) == 26
		and fronteira != FightHUDScript.METER_SEG_OFF
		and fronteira != FightHUDScript.METER_SEG_ON,
		"P1 quase cheia: 26 acesos e fronteira parcial")

	# Cheia: MAX destacado nos segmentos e no rotulo.
	meter_p1.add(meter_p1.max_value)
	textos.clear()
	rotulos(cena, textos)
	check(acesos(segs_p1, FightHUDScript.METER_SEG_MAX) == 28
		and "MAX!" in textos,
		"P1 cheia: 28 segmentos MAX e rotulo MAX!")

	# Gastar apaga segmentos.
	meter_p1.subtract(meter_p1.max_value * 0.75)
	check(acesos(segs_p1, FightHUDScript.METER_SEG_ON) == 7,
		"gastar 75% apaga segmentos (restam 7 acesos)")

	# P2 espelhado: acende a partir da direita.
	meter_p2.current_value = 0.0
	meter_p2.add(meter_p2.max_value * 0.25)
	check(acesos(segs_p2, FightHUDScript.METER_SEG_ON) == 7
		and (segs_p2[27] as ColorRect).color == FightHUDScript.METER_SEG_ON
		and (segs_p2[0] as ColorRect).color == FightHUDScript.METER_SEG_OFF,
		"P2 espelhado: 7 acesos a partir da direita")
	meter_p2.add(meter_p2.max_value)
	check(acesos(segs_p2, FightHUDScript.METER_SEG_MAX) == 28,
		"P2 cheia: 28 segmentos MAX")

	print("BARRA S-GROOVE: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
