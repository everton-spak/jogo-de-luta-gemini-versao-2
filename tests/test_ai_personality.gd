extends SceneTree
# Personalidade de CPU por personagem (ideia do 3D Fighter, aprovada
# em 2026-12-17): parametros nos .tres, IA le a personalidade do
# personagem controlado e combina com o nivel (estilo x competencia).
# godot --headless --path . --script res://tests/test_ai_personality.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func nova_ai(level: int, data: CharacterData) -> AIInputComponent:
	var ai = AIInputComponent.new()
	ai.apply_level(level)
	ai.apply_personality(data)
	ai.set_seed(12345)
	return ai

func _init() -> void:
	var balanced := load("res://data/characters/balanced.tres") as CharacterData
	var zoner := load("res://data/characters/zoner.tres") as CharacterData

	# --- Valores travados nos .tres ---
	check(balanced.ai_preferred_distance == 180.0
		and balanced.ai_aggression == 0.75
		and balanced.ai_throw_tendency == 0.7
		and balanced.ai_punish_tendency == 0.85
		and balanced.ai_retreat_tendency == 0.2,
		"Balanced: distancia 180, agressividade .75, throw .7, punish .85, recuo .2")
	check(zoner.ai_preferred_distance == 560.0
		and zoner.ai_aggression == 0.3
		and zoner.ai_throw_tendency == 0.25
		and zoner.ai_punish_tendency == 0.55
		and zoner.ai_retreat_tendency == 0.85,
		"Zoner: distancia 560, agressividade .3, throw .25, punish .55, recuo .85")
	check(zoner.ai_preferred_distance > balanced.ai_preferred_distance
		and zoner.ai_retreat_tendency > balanced.ai_retreat_tendency
		and balanced.ai_aggression > zoner.ai_aggression,
		"identidades opostas: Zoner mantem distancia, Balanced pressiona")

	# --- IA le a personalidade do personagem controlado ---
	var ai_bal = nova_ai(2, balanced)
	var ai_zon = nova_ai(2, zoner)
	check(ai_bal.character_id == "balanced"
		and ai_bal.ai_preferred_distance == 180.0
		and ai_bal.ai_aggression == 0.75,
		"IA do Balanced carrega a personalidade dele")
	check(ai_zon.character_id == "zoner"
		and ai_zon.ai_preferred_distance == 560.0
		and ai_zon.ai_retreat_tendency == 0.85,
		"IA do Zoner carrega a personalidade dele")

	# --- Efeito observavel 1: recuo a media distancia ---
	# A 300px (perto demais pro Zoner, longe pro Balanced), o Zoner
	# recua na maioria das decisoes; o Balanced avanca.
	var recuos_zoner := 0
	var avancos_balanced := 0
	for i in 200:
		var dz = ai_zon.decide(300.0, 1.0, false)
		if dz["direction"].x < 0.0: recuos_zoner += 1
		var db = ai_bal.decide(300.0, 1.0, false)
		if db["direction"].x > 0.0: avancos_balanced += 1
	check(recuos_zoner > 100,
		"Zoner a 300px recua pra distancia preferida (%d/200)" % recuos_zoner)
	check(avancos_balanced > 100,
		"Balanced a 300px avanca (%d/200)" % avancos_balanced)

	# --- Efeito observavel 2: throw/pressao de perto ---
	# Contra bloqueador a queima-roupa, Balanced tenta throw bem mais
	# que o Zoner; e o Zoner de perto recua/pokeia, nao pressiona.
	var ctx_block := {"target_blocking": true}
	var throws_balanced := 0
	var throws_zoner := 0
	var recuos_perto_zoner := 0
	for i in 200:
		ai_bal._throw_cooldown = 0
		var db = ai_bal.decide(120.0, 1.0, false, INF, true, ctx_block)
		var ab: Array = db.get("actions", [])
		if "kick_light" in ab and "punch_heavy" in ab: throws_balanced += 1
		ai_zon._throw_cooldown = 0
		var dz = ai_zon.decide(120.0, 1.0, false, INF, true, ctx_block)
		var az: Array = dz.get("actions", [])
		if "kick_light" in az and "punch_heavy" in az: throws_zoner += 1
		if dz["direction"].x < 0.0 and dz["action"] == "":
			recuos_perto_zoner += 1
	check(throws_balanced > throws_zoner + 30,
		"Balanced tenta throw mais que Zoner de perto (%d x %d em 200)"
		% [throws_balanced, throws_zoner])
	check(recuos_perto_zoner > 50,
		"Zoner de perto recua em vez de pressionar (%d/200)"
		% recuos_perto_zoner)

	# --- Nivel continua competencia: Facil fraco mesmo agressivo ---
	var facil_bal = nova_ai(0, balanced)
	var dificil_bal = nova_ai(2, balanced)
	check(facil_bal._effective_pressure() < dificil_bal._effective_pressure()
		and facil_bal._effective_throw() < dificil_bal._effective_throw()
		and facil_bal._effective_punish() < dificil_bal._effective_punish()
		and facil_bal.decision_interval_frames
			> dificil_bal.decision_interval_frames,
		"Facil com personalidade agressiva segue mais fraco que Dificil")
	check(ai_bal._effective_pressure() > ai_zon._effective_pressure()
		and ai_bal._effective_punish() > ai_zon._effective_punish()
		and ai_bal._effective_throw() > ai_zon._effective_throw(),
		"no mesmo nivel, personalidade do Balanced pressiona/pune/throw mais")

	print("PERSONALIDADE CPU: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
