extends SceneTree
# Fase 3 das caixas do SHINRYU 2.0 (2026-12-23): pacote de alcance
# do Ryu nos overrides do Balanced (normais em pe/agachados/aereos)
# com janela ativa perto dos ticks da referencia e total de cada
# golpe preservado. Dano/cancel identicos; Zoner/Ken intacto.
# LK aereo mantem ativo 12f: a referencia fica ativa em loop (16
# ticks), encurtar nao se aplica. HK perto mantido sem acao 245.
# Rode: godot --headless --path . --script res://tests/test_caixas_ryu_fase3.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond:
		falhas += 1

func _init() -> void:
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "personagens carregam")
	if balanced == null or zoner == null:
		quit(1)
		return
	# estado -> [base, override, ativo longe, ativo perto]
	var casos := {
		"StandLightPunch": ["stand_light_punch", "balanced_stand_light_punch", 3, 3],
		"StandHeavyPunch": ["stand_heavy_punch", "balanced_stand_heavy_punch", 3, 5],
		"StandLightKick": ["stand_light_kick", "balanced_stand_light_kick", 6, 4],
		"StandHeavyKick": ["stand_heavy_kick", "balanced_stand_heavy_kick", 5, 12],
		"CrouchLightPunch": ["crouch_light_punch", "balanced_crouch_light_punch", 3, 0],
		"CrouchHeavyPunch": ["crouch_heavy_punch", "balanced_crouch_heavy_punch", 5, 0],
		"CrouchLightKick": ["crouch_light_kick", "balanced_crouch_light_kick", 3, 0],
		"CrouchHeavyKick": ["crouch_heavy_kick", "balanced_crouch_heavy_kick", 9, 0],
		"AirLightPunch": ["air_light_punch", "balanced_air_light_punch", 3, 0],
		"AirHeavyPunch": ["air_heavy_punch", "balanced_air_heavy_punch", 5, 0],
		"AirLightKick": ["air_light_kick", "balanced_air_light_kick", 12, 0],
		"AirHeavyKick": ["air_heavy_kick", "balanced_air_heavy_kick", 5, 0],
	}
	for estado in casos:
		var c: Array = casos[estado]
		var caminho := "res://data/moves/%s.tres" % c[1]
		check(String(balanced.move_data_overrides.get(estado, "")) == caminho,
			"%s override do Balanced" % estado)
		check(not zoner.move_data_overrides.has(estado),
			"%s sem override no Zoner" % estado)
		var base = load("res://data/moves/%s.tres" % c[0])
		var over = load(caminho)
		check(base != null and over != null, "%s .tres carregam" % estado)
		if base == null or over == null:
			continue
		check(over.active_frames == c[2], "%s ativo %df" % [estado, c[2]])
		if c[3] > 0:
			check(over.active_frames_close == c[3],
				"%s ativo perto %df" % [estado, c[3]])
		check(over.startup_frames + over.active_frames + over.recovery_frames
				== base.startup_frames + base.active_frames + base.recovery_frames,
			"%s total preservado" % estado)
		check(over.damage == base.damage and over.hitstun == base.hitstun
			and over.knockback == base.knockback
			and over.can_cancel_self == base.can_cancel_self,
			"%s dano/cancel identicos" % estado)
	# Bordas de alcance da referencia.
	var bordas := {
		"balanced_stand_light_punch": [148.0, 209.0],
		"balanced_stand_heavy_punch": [150.0, 232.5],
		"balanced_stand_light_kick": [211.5, 282.5],
		"balanced_stand_heavy_kick": [188.5, 240.5],
	}
	for nome in bordas:
		var d = load("res://data/moves/%s.tres" % nome)
		check(is_equal_approx(d.offset_close.x + d.size_close.x / 2.0, bordas[nome][0])
			and is_equal_approx(d.offset_far.x + d.size_far.x / 2.0, bordas[nome][1]),
			"%s bordas perto/longe Ryu" % nome)
	var simples := {
		"balanced_crouch_light_punch": 195.0,
		"balanced_crouch_heavy_punch": 129.5,
		"balanced_crouch_light_kick": 240.0,
		"balanced_crouch_heavy_kick": 254.0,
		"balanced_air_light_punch": 216.5,
		"balanced_air_heavy_punch": 201.0,
		"balanced_air_light_kick": 121.5,
		"balanced_air_heavy_kick": 227.5,
	}
	for nome in simples:
		var d = load("res://data/moves/%s.tres" % nome)
		check(is_equal_approx(d.hitbox_offset.x + d.hitbox_size.x / 2.0, simples[nome]),
			"%s borda Ryu %.1f" % [nome, simples[nome]])
	print("CAIXAS RYU FASE 3: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
