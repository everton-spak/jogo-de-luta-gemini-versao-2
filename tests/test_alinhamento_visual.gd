extends SceneTree
# Alinhamento visual dos sprites (2026-12-23): offset Y de display
# por personagem/postura/animacao (CharacterData sprite_y_* +
# sprite_anim_y_offsets, aplicado em AnimatedSprite2D.offset pelo
# PostureComponent) pra prender os pes no chao (y=130) sem mexer em
# hitbox, hurtbox, corpo/pushbox, fisica ou hash de gameplay.
# Medido antes: Balanced vazava +18px em pe e +20 agachado, ataques
# no chao ate +80 (tatsumaki agachado, animacao em pe com
# deslocamento visual da postura agachada).
# ERRO corrigido depois: os valores declarados sao pixels do jogo,
# mas AnimatedSprite2D.offset e multiplicado pela escala do sprite
# (scale.y=3,00472); aplicar -18 cru levantava -54 na tela e o
# personagem flutuava 38px no idle. PostureComponent divide pela
# escala, e este teste trava o PE RENDERIZADO perto do chao, nao
# so o valor cru do offset.
# Junto, a pedido do autor: fundo da hitbox do LK agachado e do
# sweep compartilhados (Zoner; Balanced tem override proprio)
# cortado em y=130, topo e alcance horizontal preservados.
# Rode: godot --headless --path . --script res://tests/test_alinhamento_visual.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1


# Pior fundo renderizado (pixel opaco mais baixo) da animacao
# atual, em pixels do jogo relativos a origem: posicao do sprite
# + escala * (offset + fundo da textura - metade da altura).
func pior_fundo_renderizado(spr) -> float:
	var pior := -9999.0
	for f in spr.sprite_frames.get_frame_count(spr.animation):
		var tex = spr.sprite_frames.get_frame_texture(spr.animation, f)
		var img = tex.get_image()
		var h: int = img.get_height()
		var bottom := -1
		for y in range(h - 1, -1, -1):
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.05:
					bottom = y
					break
			if bottom >= 0:
				break
		var fundo: float = spr.position.y + spr.scale.y * \
			(spr.offset.y + float(bottom + 1) - float(h) / 2.0)
		pior = maxf(pior, fundo)
	return pior

func _init() -> void:
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return
	# Balanced e Zoner publicado usam o mesmo conjunto Shin Ryu:
	# mesmos offsets visuais declarados.
	for data in [balanced, zoner]:
		check(data.sprite_y_stand == -18.0
			and data.sprite_y_crouch == -20.0
			and data.sprite_y_air == 0.0,
			"%s declara offset visual por postura" % data.character_id)
		check(float(data.sprite_anim_y_offsets.get("crouch:tatsumaki", 0.0)) == -60.0
			and float(data.sprite_anim_y_offsets.get("crouch:hadouken_crouch", 0.0)) == -48.0
			and float(data.sprite_anim_y_offsets.get("crouch:hk_crouch", 0.0)) == -6.0,
			"%s declara extras de animacao agachada" % data.character_id)
	# Corte das hitboxes agachadas compartilhadas: fundo em 130,
	# topo, borda, dano e janela ativa preservados.
	var lk = load("res://data/moves/crouch_light_kick.tres")
	check(lk.hitbox_offset == Vector2(157, 110)
		and lk.hitbox_size == Vector2(114, 40),
		"LK agachado compartilhado cortado no chao")
	check(is_equal_approx(lk.hitbox_offset.y + lk.hitbox_size.y / 2.0, 130.0)
		and is_equal_approx(lk.hitbox_offset.y - lk.hitbox_size.y / 2.0, 90.0)
		and is_equal_approx(lk.hitbox_offset.x + lk.hitbox_size.x / 2.0, 214.0)
		and lk.damage == 45 and lk.active_frames == 8,
		"LK agachado: fundo 130, topo/borda/dano/active preservados")
	var sweep = load("res://data/moves/crouch_heavy_kick.tres")
	check(sweep.hitbox_offset == Vector2(154, 99.25)
		and sweep.hitbox_size == Vector2(125, 61.5),
		"sweep compartilhado cortado no chao")
	check(is_equal_approx(sweep.hitbox_offset.y + sweep.hitbox_size.y / 2.0, 130.0)
		and is_equal_approx(sweep.hitbox_offset.y - sweep.hitbox_size.y / 2.0, 68.5)
		and is_equal_approx(sweep.hitbox_offset.x + sweep.hitbox_size.x / 2.0, 216.5)
		and sweep.damage == 90 and sweep.active_frames == 12,
		"sweep: fundo 130, topo/borda/dano/active preservados")
	# Overrides do Balanced intactos (fundo ja estava em 130).
	var blk = load("res://data/moves/balanced_crouch_light_kick.tres")
	var bsw = load("res://data/moves/balanced_crouch_heavy_kick.tres")
	check(is_equal_approx(blk.hitbox_offset.y + blk.hitbox_size.y / 2.0, 130.0)
		and is_equal_approx(bsw.hitbox_offset.y + bsw.hitbox_size.y / 2.0, 130.0),
		"overrides agachados do Balanced intactos")
	# Cena: offset aplicado por postura e por animacao, caixas e
	# corpo sem mudanca.
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await process_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	p1.apply_character(balanced)
	p2.apply_character(zoner)
	var pos1 = p1.get_component("PostureComponent")
	var spr1 = p1.get_node("AnimatedSprite2D")
	var anim1 = p1.get_component("AnimatedSpriteComponent")
	check(pos1 != null and spr1 != null and anim1 != null,
		"componentes de postura/sprite existem")
	if pos1 == null or spr1 == null or anim1 == null:
		quit(1)
		return
	pos1.apply("stand")
	anim1.play("idle")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -18.0)
		and absf(pior_fundo_renderizado(spr1) - 130.0) <= 2.0,
		"Balanced em pe: -18px renderizados, pe no chao")
	pos1.apply("crouch")
	anim1.play("crouch_idle")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -20.0)
		and absf(pior_fundo_renderizado(spr1) - 130.0) <= 2.0,
		"Balanced agachado: -20px renderizados, pe no chao")
	anim1.play("tatsumaki")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -80.0)
		and absf(pior_fundo_renderizado(spr1) - 130.0) <= 2.0,
		"Balanced tatsumaki agachado: -80px renderizados, pe no chao")
	anim1.play("hadouken_crouch")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -68.0)
		and absf(pior_fundo_renderizado(spr1) - 130.0) <= 2.0,
		"Balanced hadouken agachado: -68px renderizados, pe no chao")
	pos1.apply("stand")
	anim1.play("tatsumaki")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -18.0),
		"Balanced tatsumaki em pe volta pra base -18px")
	pos1.apply("air")
	anim1.play("jump_neutral")
	check(is_equal_approx(spr1.offset.y, 0.0),
		"Balanced no ar: sem offset (leitura do pulo preservada)")
	anim1.play("fall")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -30.0),
		"Balanced fall: extra -30px renderizados")
	# Gameplay intacto: corpo, hurtbox e posicao do sprite na cena
	# nao mudam com o offset de display.
	check(pos1.stand_size == Vector2(125, 305.5)
		and pos1.crouch_size == Vector2(125, 182)
		and pos1.air_size == Vector2(104, 260),
		"corpo/pushbox intacto")
	pos1.apply("stand")
	check(pos1.current_hurt_size == Vector2(166, 315)
		and is_equal_approx(spr1.position.y, -21.45),
		"hurtbox e posicao base do sprite intactas")
	# Trocar de personagem reaplica os offsets declarados.
	p1.apply_character(zoner)
	pos1.apply("crouch")
	anim1.play("crouch_idle")
	check(is_equal_approx(spr1.offset.y * spr1.scale.y, -20.0)
		and absf(pior_fundo_renderizado(spr1) - 130.0) <= 2.0,
		"trocar personagem reaplica offset, pe no chao")
	print("TESTE ALINHAMENTO VISUAL: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
