extends SceneTree
# Garantia de cobertura da hurtbox (2026-12-23): recentralizacao
# aerea dos dois e ajustes finos de agachado, sem exagero em X/Y.
# Criterio: fundo y=130 em pe/agachado; sobra vazia <= 15px em
# pe/agachado e topo aereo <= 25px no frame do meio da postura;
# centro Y aereo perto do sprite. Retangulos do sprite abaixo sao
# os pixels renderizados medidos na auditoria de cobertura, ja com
# offset visual corrigido, relativos a origem do lutador.
# Rode: godot --headless --path . --script res://tests/test_cobertura_hurtbox.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func caixa(centro: Vector2, tamanho: Vector2) -> Rect2:
	return Rect2(centro - tamanho / 2.0, tamanho)

func sobra_maxima(hurt: Rect2, sprite: Rect2) -> float:
	return maxf(
		maxf(sprite.position.x - hurt.position.x,
			hurt.end.x - sprite.end.x),
		maxf(sprite.position.y - hurt.position.y,
			hurt.end.y - sprite.end.y))

func sobrepoe_y(a_centro: float, a_altura: float, b_centro: float, b_altura: float) -> bool:
	return a_centro - a_altura / 2.0 < b_centro + b_altura / 2.0 \
		and b_centro - b_altura / 2.0 < a_centro + a_altura / 2.0

func _init() -> void:
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return

	# Valores exatos aprovados; em pe nao muda.
	check(balanced.hurt_stand_size == Vector2(166, 315)
		and balanced.hurt_stand_pos == Vector2(0, -27.5)
		and balanced.hurt_crouch_size == Vector2(160, 205)
		and balanced.hurt_crouch_pos == Vector2(0, 27.5)
		and balanced.hurt_air_size == Vector2(114, 231)
		and balanced.hurt_air_pos == Vector2(0, -2),
		"Balanced hurtbox recentralizada/agachada exata")
	check(zoner.hurt_stand_size == Vector2(125, 314)
		and zoner.hurt_stand_pos == Vector2(0, -27)
		and zoner.hurt_crouch_size == Vector2(125, 213)
		and zoner.hurt_crouch_pos == Vector2(0, 23.5)
		and zoner.hurt_air_size == Vector2(130, 240)
		and zoner.hurt_air_pos == Vector2(0, -42),
		"Zoner hurtbox recentralizada/agachada exata")

	# Fundo exato no chao em pe e agachado, nos dois.
	for dados in [balanced, zoner]:
		check(is_equal_approx(dados.hurt_stand_pos.y + dados.hurt_stand_size.y / 2.0, 130.0)
			and is_equal_approx(dados.hurt_crouch_pos.y + dados.hurt_crouch_size.y / 2.0, 130.0),
			"%s fundo em pe/agachado em y=130" % dados.character_id)

	# Cobertura sem sobra exagerada no frame do meio.
	var sprites := {
		"balanced_stand": Rect2(-103, -210, 206, 340),
		"balanced_crouch": Rect2(-115, -89, 230, 219),
		"balanced_air": Rect2(-88, -141.25, 177, 285),
		"zoner_stand": Rect2(-68.5, -204, 158, 334),
		"zoner_crouch": Rect2(-63.5, -100, 156, 230),
		"zoner_air": Rect2(-58, -158.25, 156, 229),
	}
	var hurts := {
		"balanced_stand": caixa(balanced.hurt_stand_pos, balanced.hurt_stand_size),
		"balanced_crouch": caixa(balanced.hurt_crouch_pos, balanced.hurt_crouch_size),
		"balanced_air": caixa(balanced.hurt_air_pos, balanced.hurt_air_size),
		"zoner_stand": caixa(zoner.hurt_stand_pos, zoner.hurt_stand_size),
		"zoner_crouch": caixa(zoner.hurt_crouch_pos, zoner.hurt_crouch_size),
		"zoner_air": caixa(zoner.hurt_air_pos, zoner.hurt_air_size),
	}
	for chave in ["balanced_stand", "balanced_crouch", "zoner_stand", "zoner_crouch"]:
		check(sobra_maxima(hurts[chave], sprites[chave]) <= 15.0,
			"%s sobra vazia <= 15px" % chave)
	for chave in ["balanced_air", "zoner_air"]:
		var hurt: Rect2 = hurts[chave]
		var sprite: Rect2 = sprites[chave]
		check(sprite.position.y - hurt.position.y <= 25.0,
			"%s sobra de topo aereo <= 25px" % chave)
		check(sobra_maxima(hurt, sprite) <= 25.0,
			"%s sobra aerea total <= 25px" % chave)
		check(absf(hurt.get_center().y - sprite.get_center().y) <= 5.0,
			"%s centro Y aereo perto do sprite" % chave)

	# Corpo/pushbox e throw intactos na cena aplicada.
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await process_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	p1.apply_character(balanced)
	p2.apply_character(zoner)
	var pos1 = p1.get_component("PostureComponent")
	var pos2 = p2.get_component("PostureComponent")
	var throw1 = p1.get_component("ThrowHurtboxComponent")
	check(pos1 != null and pos2 != null and throw1 != null,
		"componentes de postura/throw existem")
	if pos1 == null or pos2 == null or throw1 == null:
		quit(1)
		return
	check(pos1.stand_size == Vector2(125, 305.5)
		and pos1.crouch_size == Vector2(125, 182)
		and pos1.air_size == Vector2(104, 260)
		and pos2.stand_size == pos1.stand_size
		and pos2.crouch_size == pos1.crouch_size
		and pos2.air_size == pos1.air_size,
		"corpo/pushbox intacto nos dois")
	pos1.apply("stand")
	check(throw1.box_size == Vector2(115, 290.5)
		and throw1.box_offset == pos1.stand_pos,
		"throw box derivada intacta em pe")
	pos1.apply("crouch")
	check(pos1.current_hurt_size == Vector2(160, 205)
		and pos1.current_hurt_pos == Vector2(0, 27.5),
		"Balanced agachado aplicado na cena")
	pos2.apply("air")
	check(pos2.current_hurt_size == Vector2(130, 240)
		and pos2.current_hurt_pos == Vector2(0, -42),
		"Zoner aereo aplicado na cena")

	# Rasteiras dos dois sobrepoem hurtbox em pe/agachada dos dois.
	for golpe in ["balanced_crouch_light_kick", "balanced_crouch_heavy_kick",
			"crouch_light_kick", "crouch_heavy_kick"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				balanced.hurt_stand_pos.y, balanced.hurt_stand_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				balanced.hurt_crouch_pos.y, balanced.hurt_crouch_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				zoner.hurt_stand_pos.y, zoner.hurt_stand_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				zoner.hurt_crouch_pos.y, zoner.hurt_crouch_size.y),
			"%s sobrepoe hurtboxes em pe/agachada" % golpe)

	# Jump-ins a +50px acertam defensor em pe, nao agachado.
	for golpe in ["balanced_air_light_punch", "balanced_air_heavy_punch"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				balanced.hurt_stand_pos.y, balanced.hurt_stand_size.y)
			and not sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				balanced.hurt_crouch_pos.y, balanced.hurt_crouch_size.y),
			"%s jump-in coerente contra Balanced" % golpe)
	# LP aereo compartilhado e baixo/alto (centro -60, altura 91):
	# a +50px ja sobrepunha o agachado antes deste ajuste, entao o
	# cenario coerente dele e +80px; HP usa +50px como o Balanced.
	for golpe_altura in [["air_light_punch", 80.0], ["air_heavy_punch", 50.0]]:
		var d = load("res://data/moves/%s.tres" % golpe_altura[0])
		var altura: float = golpe_altura[1]
		check(sobrepoe_y(d.hitbox_offset.y - altura, d.hitbox_size.y,
				zoner.hurt_stand_pos.y, zoner.hurt_stand_size.y)
			and not sobrepoe_y(d.hitbox_offset.y - altura, d.hitbox_size.y,
				zoner.hurt_crouch_pos.y, zoner.hurt_crouch_size.y),
			"%s jump-in coerente contra Zoner" % golpe_altura[0])

	print("COBERTURA HURTBOX: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
