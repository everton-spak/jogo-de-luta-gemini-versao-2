extends SceneTree
# Fase 5 das caixas do SHINRYU 2.0 (2026-12-23): hurtbox por
# personagem via CharacterData. Balanced acompanha o Ryu (em pe
# 166x315, agachada 160x205, aerea 114x231 recentralizada, fundo no chao y=130),
# Zoner mantem a referencia anterior (125x314, 125x213,
# 130x240 recentralizada). Corpo/pushbox, chao, parede e throw box intactos;
# hurtbox no membro estendido continua fora.
# Rode: godot --headless --path . --script res://tests/test_caixas_ryu_fase5.gd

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
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return
	check(balanced.hurt_stand_size == Vector2(166, 315)
		and balanced.hurt_stand_pos == Vector2(0, -27.5)
		and balanced.hurt_crouch_size == Vector2(160, 205)
		and balanced.hurt_crouch_pos == Vector2(0, 27.5)
		and balanced.hurt_air_size == Vector2(114, 231)
		and balanced.hurt_air_pos == Vector2(0, -2),
		"Balanced declara hurtbox do Ryu")
	check(zoner.hurt_stand_size == Vector2(125, 314)
		and zoner.hurt_crouch_size == Vector2(125, 213)
		and zoner.hurt_air_size == Vector2(130, 240),
		"Zoner declara hurtbox anterior")
	check(is_equal_approx(balanced.hurt_stand_pos.y + balanced.hurt_stand_size.y / 2.0, 130.0)
		and is_equal_approx(balanced.hurt_crouch_pos.y + balanced.hurt_crouch_size.y / 2.0, 130.0),
		"hurtbox do Balanced termina no chao")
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
	check(pos1 != null and pos2 != null, "PostureComponents existem")
	if pos1 == null or pos2 == null:
		quit(1)
		return
	pos1.apply("stand")
	pos2.apply("stand")
	check(pos1.current_hurt_size == Vector2(166, 315)
		and pos1.current_hurt_pos == Vector2(0, -27.5),
		"P1 Balanced hurtbox em pe aplicada")
	check(pos2.current_hurt_size == Vector2(125, 314)
		and pos2.current_hurt_pos == Vector2(0, -27),
		"P2 Zoner hurtbox em pe mantida")
	pos1.apply("crouch")
	check(pos1.current_hurt_size == Vector2(160, 205),
		"P1 Balanced hurtbox agachada aplicada")
	pos1.apply("air")
	check(pos1.current_hurt_size == Vector2(114, 231),
		"P1 Balanced hurtbox aerea aplicada")
	# Corpo/pushbox intacto nos dois.
	check(pos1.stand_size == Vector2(125, 305.5)
		and pos2.stand_size == Vector2(125, 305.5)
		and pos1.crouch_size == Vector2(125, 182)
		and pos1.air_size == Vector2(104, 260),
		"corpo/pushbox intacto")
	# Trocar de personagem troca a hurtbox e voltar restaura.
	p1.apply_character(zoner)
	pos1.apply("stand")
	check(pos1.current_hurt_size == Vector2(125, 314),
		"trocar pra Zoner troca hurtbox")
	p1.apply_character(balanced)
	pos1.apply("stand")
	check(pos1.current_hurt_size == Vector2(166, 315),
		"voltar pra Balanced restaura hurtbox Ryu")
	# Sweep/LK agachado do Balanced sobrepoem a hurtbox dele e do Zoner.
	for golpe in ["balanced_crouch_light_kick", "balanced_crouch_heavy_kick"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				balanced.hurt_stand_pos.y, balanced.hurt_stand_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				balanced.hurt_crouch_pos.y, balanced.hurt_crouch_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				zoner.hurt_stand_pos.y, zoner.hurt_stand_size.y)
			and sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				zoner.hurt_crouch_pos.y, zoner.hurt_crouch_size.y),
			"%s sobrepoe hurtboxes em pe/agachada dos dois" % golpe)
	# Jump-in a +50px acerta defensor Balanced em pe, nao agachado.
	for golpe in ["balanced_air_light_punch", "balanced_air_heavy_punch"]:
		var d = load("res://data/moves/%s.tres" % golpe)
		check(sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				balanced.hurt_stand_pos.y, balanced.hurt_stand_size.y)
			and not sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				balanced.hurt_crouch_pos.y, balanced.hurt_crouch_size.y),
			"%s jump-in coerente contra Balanced" % golpe)
	print("CAIXAS RYU FASE 5: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
