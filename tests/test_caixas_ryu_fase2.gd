extends SceneTree
# Fase 2 das caixas do SHINRYU 2.0 (2026-12-23): normais em pe do
# Balanced com centro Y/altura do sprite do Ryu, largura e borda de
# alcance atuais preservadas, via overrides. HK perto mantido: a cena
# usa o grupo 245, sem acao correspondente no AIR do SHINRYU 2.0, e
# nao se inventa caixa. Dano/frame/cancel/janela identicos; Zoner intacto.
# Rode: godot --headless --path . --script res://tests/test_caixas_ryu_fase2.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

const CAMPOS_IGUAIS := [
	"startup_frames", "animation_name",
	"recovery_state", "charge_pause_frame", "charge_pause_tick",
	"anim_close", "anim_far", "hitbox_offset", "hitbox_size",
	"damage", "hitstun", "knockback", "attack_level", "can_cancel_self",
	"spawn_marker_name", "spawn_marker_alt", "proj_speed", "proj_speed_y",
	"proj_damage", "proj_hitstun", "proj_knockback", "spawn_tick",
]

func _init() -> void:
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return
	# estado -> [base, override, centro perto, tamanho perto,
	#             centro longe, tamanho longe]
	var casos := {
		"StandLightPunch": ["stand_light_punch", "balanced_stand_light_punch",
			Vector2(95, -113), Vector2(106, 126),
			Vector2(123, -113), Vector2(172, 60)],
		"StandHeavyPunch": ["stand_heavy_punch", "balanced_stand_heavy_punch",
			Vector2(88, -46), Vector2(124, 81),
			Vector2(148, -121), Vector2(169, 63)],
		"StandLightKick": ["stand_light_kick", "balanced_stand_light_kick",
			Vector2(144, 20), Vector2(135, 147),
			Vector2(152, -32), Vector2(261, 72)],
		"StandHeavyKick": ["stand_heavy_kick", "balanced_stand_heavy_kick",
			Vector2(155, -61), Vector2(67, 158),
			Vector2(148, -124), Vector2(185, 171)],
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
		check(over.offset_close == c[2] and over.size_close == c[3],
			"%s perto centro/tamanho Ryu" % estado)
		check(over.offset_far == c[4] and over.size_far == c[5],
			"%s longe centro/tamanho Ryu" % estado)
		var iguais := true
		for campo in CAMPOS_IGUAIS:
			if over.get(campo) != base.get(campo):
				iguais = false
		check(iguais, "%s dano/cancel identicos" % estado)
	# HK perto sem acao 245 no AIR: caixa compartilhada mantida no override.
	var hk = load("res://data/moves/balanced_stand_heavy_kick.tres")
	var hk_base = load("res://data/moves/stand_heavy_kick.tres")
	check(hk.offset_close == hk_base.offset_close
		and hk.size_close == hk_base.size_close,
		"HK perto mantido sem inventar caixa (sem acao 245)")
	print("CAIXAS RYU FASE 2: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
