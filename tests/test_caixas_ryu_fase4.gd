extends SceneTree
# Fase 4 das caixas do SHINRYU 2.0 (2026-12-23): especiais do
# Balanced via overrides, caixa unica documentada onde a referencia
# e em fases (shoryuken altura da uniao cortada pela metade,
# tatsumaki uniao; janela ativa mantida nos golpes de viagem
# (tatsumaki/joudan), porque o deslocamento vive na fase ativa e
# encurtar mudaria a distancia, nao so a caixa. Joudan pela acao 1302. Divekick mantem a caixa atual (acao 645 nao e o divekick
# atual) e throw mantem a caixa (sem importar a coluna de grab);
# nos dois so a janela ativa encurta pros ticks da referencia.
# Total/dano/cancel preservados; Zoner intacto.
# Rode: godot --headless --path . --script res://tests/test_caixas_ryu_fase4.gd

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
	# estado -> [base, override, centro, tamanho, ativo]
	var casos := {
		"ShoryukenLight": ["shoryuken_light", "balanced_shoryuken_light",
			Vector2(67, -104), Vector2(129, 260), 13],
		"ShoryukenHeavy": ["shoryuken_heavy", "balanced_shoryuken_heavy",
			Vector2(81, -101), Vector2(129, 260), 22],
		"StandTatsumakiLight": ["stand_tatsumaki_light", "balanced_stand_tatsumaki_light",
			Vector2(129, -128), Vector2(264, 150), 40],
		"StandTatsumakiHeavy": ["stand_tatsumaki_heavy", "balanced_stand_tatsumaki_heavy",
			Vector2(129, -142), Vector2(227, 213), 40],
		"CrouchTatsumakiLight": ["crouch_tatsumaki_light", "balanced_crouch_tatsumaki_light",
			Vector2(129, -128), Vector2(264, 150), 40],
		"CrouchTatsumakiHeavy": ["crouch_tatsumaki_heavy", "balanced_crouch_tatsumaki_heavy",
			Vector2(129, -142), Vector2(227, 213), 40],
		"AirTatsumakiLight": ["air_tatsumaki_light", "balanced_air_tatsumaki_light",
			Vector2(129, -128), Vector2(264, 150), 40],
		"AirTatsumakiHeavy": ["air_tatsumaki_heavy", "balanced_air_tatsumaki_heavy",
			Vector2(129, -142), Vector2(227, 213), 40],
		"StandJoudanLight": ["stand_joudan_light", "balanced_stand_joudan_light",
			Vector2(148, -101), Vector2(217, 150), 50],
		"StandJoudanHeavy": ["stand_joudan_heavy", "balanced_stand_joudan_heavy",
			Vector2(148, -101), Vector2(217, 150), 50],
		"AirDivekickLight": ["air_divekick_light", "balanced_air_divekick_light",
			Vector2(78, 65), Vector2(90, 75), 6],
		"AirDivekickHeavy": ["air_divekick_heavy", "balanced_air_divekick_heavy",
			Vector2(82, 65), Vector2(95, 78), 6],
		"NormalThrowState": ["normal_throw", "balanced_normal_throw",
			Vector2(60, -80), Vector2(50, 50), 4],
	}
	for estado in casos:
		var c: Array = casos[estado]
		var caminho := "res://data/moves/%s.tres" % c[1]
		check(String(balanced.move_data_overrides.get(estado, "")) == caminho,
			"%s override do Balanced" % estado)
		if estado.begins_with("Shoryuken"):
			check(String(zoner.move_data_overrides.get(estado, "")).contains("zoner_flash"),
				"%s Zoner mantem flash proprio" % estado)
		else:
			check(not zoner.move_data_overrides.has(estado),
				"%s sem override no Zoner" % estado)
		var base = load("res://data/moves/%s.tres" % c[0])
		var over = load(caminho)
		check(base != null and over != null, "%s .tres carregam" % estado)
		if base == null or over == null:
			continue
		check(over.hitbox_offset == c[2] and over.hitbox_size == c[3],
			"%s caixa unica documentada" % estado)
		check(over.active_frames == c[4], "%s ativo %df" % [estado, c[4]])
		check(over.startup_frames + over.active_frames + over.recovery_frames
				== base.startup_frames + base.active_frames + base.recovery_frames,
			"%s total preservado" % estado)
		check(over.damage == base.damage and over.hitstun == base.hitstun
			and over.knockback == base.knockback
			and over.can_cancel_self == base.can_cancel_self,
			"%s dano/cancel identicos" % estado)
	print("CAIXAS RYU FASE 4: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
