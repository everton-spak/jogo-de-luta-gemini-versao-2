extends SceneTree
# Deslocamentos obvios do SHINRYU 2.0 (2026-12-22): overrides do
# Balanced com centro/altura acompanhando o sprite do Ryu, borda de
# alcance atual preservada, sem pacote de alcance. Dano, frame data,
# cancel e janela ativa identicos ao compartilhado; Zoner/Ken intacto.
# Rode: godot --headless --path . --script res://tests/test_caixas_ryu_deslocamento.gd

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

const CAMPOS_IGUAIS := [
	"startup_frames", "active_frames", "recovery_frames",
	"active_frames_close", "recovery_frames_close", "animation_name",
	"recovery_state", "charge_pause_frame", "charge_pause_tick",
	"anim_close", "anim_far", "damage", "hitstun", "knockback",
	"attack_level", "can_cancel_self", "spawn_marker_name",
	"spawn_marker_alt", "proj_speed", "proj_speed_y", "proj_damage",
	"proj_hitstun", "proj_knockback", "spawn_tick",
]

func _init() -> void:
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return
	# estado -> [compartilhado, override, centro, tamanho, borda]
	var casos := {
		"StandHeavyPunch": ["stand_heavy_punch", "balanced_stand_heavy_punch",
			Vector2(133, -46), Vector2(50, 81), 158.0],
		"AirLightPunch": ["air_light_punch", "balanced_air_light_punch",
			Vector2(98, -148), Vector2(64, 91), 130.0],
		"AirHeavyPunch": ["air_heavy_punch", "balanced_air_heavy_punch",
			Vector2(123, -83), Vector2(136, 50), 191.0],
		"AirLightKick": ["air_light_kick", "balanced_air_light_kick",
			Vector2(73, -35), Vector2(75, 78), 110.5],
		"CrouchLightKick": ["crouch_light_kick", "balanced_crouch_light_kick",
			Vector2(157, 97), Vector2(114, 66), 214.0],
		"CrouchHeavyKick": ["crouch_heavy_kick", "balanced_crouch_heavy_kick",
			Vector2(154, 76), Vector2(125, 85), 216.5],
	}
	for estado in casos:
		var c: Array = casos[estado]
		var caminho := "res://data/moves/%s.tres" % c[1]
		check(String(balanced.move_data_overrides.get(estado, "")) == caminho,
			"%s override do Balanced aponta %s" % [estado, c[1]])
		check(not zoner.move_data_overrides.has(estado),
			"%s sem override no Zoner" % estado)
		var base = load("res://data/moves/%s.tres" % c[0])
		var over = load(caminho)
		check(base != null and over != null, "%s .tres carregam" % estado)
		if base == null or over == null:
			continue
		var centro: Vector2
		var tamanho: Vector2
		if estado == "StandHeavyPunch":
			centro = over.offset_close
			tamanho = over.size_close
			check(over.offset_far == Vector2(162, -121) and over.size_far == Vector2(103, 63),
				"HP longe: leitura Ryu fase 2, borda preservada")
			check(over.hitbox_offset == base.hitbox_offset
				and over.hitbox_size == base.hitbox_size,
				"HP perto: hitbox base identica")
		else:
			centro = over.hitbox_offset
			tamanho = over.hitbox_size
			check(over.offset_close == base.offset_close
				and over.size_close == base.size_close
				and over.offset_far == base.offset_far
				and over.size_far == base.size_far,
				"%s variantes perto/longe identicas" % estado)
		check(centro == c[2] and tamanho == c[3],
			"%s caixa %s %s" % [estado, str(c[2]), str(c[3])])
		check(is_equal_approx(centro.x + tamanho.x / 2.0, c[4]),
			"%s borda preservada %.1f" % [estado, c[4]])
		var iguais := true
		for campo in CAMPOS_IGUAIS:
			if over.get(campo) != base.get(campo):
				iguais = false
		check(iguais, "%s dano/frame/cancel/janela identicos ao compartilhado" % estado)
	# Compartilhados (Zoner/Ken) intactos nos valores pos-fase 5.
	var shp = load("res://data/moves/stand_heavy_punch.tres")
	check(shp.offset_close == Vector2(133, -136) and shp.size_close == Vector2(50, 98),
		"compartilhado HP perto intacto (upper do Ken)")
	# Sobreposicao com hurtboxes pos-fase 5.
	var cena = load("res://scenes/player.tscn")
	var lutador = cena.instantiate()
	var postura = lutador.get_node_or_null("Component/PostureComponent")
	check(postura != null, "PostureComponent existe")
	if postura != null:
		for golpe in ["balanced_crouch_light_kick", "balanced_crouch_heavy_kick"]:
			var d = load("res://data/moves/%s.tres" % golpe)
			check(sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				postura.hurt_stand_pos.y, postura.hurt_stand_size.y),
				"%s sobrepoe hurtbox em pe" % golpe)
			check(sobrepoe_y(d.hitbox_offset.y, d.hitbox_size.y,
				postura.hurt_crouch_pos.y, postura.hurt_crouch_size.y),
				"%s sobrepoe hurtbox agachada" % golpe)
			check(d.hitbox_offset.y + d.hitbox_size.y / 2.0 <= 130.0,
				"%s fundo nao passa do chao" % golpe)
		# Jump-ins do Balanced a +50px: socos acertam em pe, nao agachado;
		# LK aereo, agora baixo como o sprite, tambem alcanca agachado.
		for golpe in ["balanced_air_light_punch", "balanced_air_heavy_punch"]:
			var d = load("res://data/moves/%s.tres" % golpe)
			check(sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				postura.hurt_stand_pos.y, postura.hurt_stand_size.y),
				"%s a +50px acerta defensor em pe" % golpe)
			check(not sobrepoe_y(d.hitbox_offset.y - 50.0, d.hitbox_size.y,
				postura.hurt_crouch_pos.y, postura.hurt_crouch_size.y),
				"%s a +50px nao acerta defensor agachado" % golpe)
		var lk = load("res://data/moves/balanced_air_light_kick.tres")
		check(sobrepoe_y(lk.hitbox_offset.y - 50.0, lk.hitbox_size.y,
			postura.hurt_stand_pos.y, postura.hurt_stand_size.y),
			"balanced_air_light_kick a +50px acerta defensor em pe")
		check(sobrepoe_y(lk.hitbox_offset.y - 50.0, lk.hitbox_size.y,
			postura.hurt_crouch_pos.y, postura.hurt_crouch_size.y),
			"balanced_air_light_kick baixo alcanca defensor agachado")
	lutador.free()
	print("TESTE CAIXAS RYU DESLOCAMENTO: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
