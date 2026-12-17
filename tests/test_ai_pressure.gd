extends SceneTree
# IA de pressao de perto: confirma combo no hit-confirm (leve ->
# forte -> especial), throw (LK+HP) contra bloqueador, punish de
# recovery ao alcance, poke baixo no alcance real e nada de hadouken
# a queima-roupa. Sem cena: decide/tick puros com contexto.
# godot --headless --path . --script res://tests/test_ai_pressure.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func nova_ai(level: int) -> AIInputComponent:
	var ai = AIInputComponent.new()
	ai.apply_level(level)
	ai.apply_personality(load("res://data/characters/balanced.tres"))
	ai.ai_aggression = 1.0 # isola pressao/punish/throw da personalidade
	ai.ai_throw_tendency = 1.0
	ai.ai_punish_tendency = 1.0
	ai.set_seed(12345)
	return ai

func eh_throw(d: Dictionary) -> bool:
	var actions: Array = d.get("actions", [])
	return "kick_light" in actions and "punch_heavy" in actions

func _init() -> void:
	# --- Chances por nivel: Dificil pressiona/throw mais que Normal/Facil ---
	var facil = nova_ai(0)
	var normal = nova_ai(1)
	var dificil = nova_ai(2)
	check(dificil.pressure_chance > normal.pressure_chance
		and normal.pressure_chance > facil.pressure_chance,
		"pressure_chance cresce com o nivel (%.2f/%.2f/%.2f)" % [
			facil.pressure_chance, normal.pressure_chance,
			dificil.pressure_chance])
	check(dificil.throw_chance > normal.throw_chance
		and normal.throw_chance > facil.throw_chance,
		"throw_chance cresce com o nivel (%.2f/%.2f/%.2f)" % [
			facil.throw_chance, normal.throw_chance, dificil.throw_chance])

	# --- Combo confirmado: leve conectado vira forte ---
	var ai_combo = nova_ai(2)
	ai_combo.pressure_chance = 1.0
	var ctx_leve := {"self_hit_confirmed": true, "self_attacking": true,
		"self_tier": 1, "target_hurt": true}
	var d_combo = ai_combo.decide(130.0, 1.0, false, INF, false, ctx_leve)
	check(d_combo["action"] in ["punch_heavy", "kick_heavy"],
		"leve conectado confirma pra forte (%s)" % d_combo["action"])

	# --- Forte conectado (Balanced) enfileira Tatsumaki 214+LK ---
	# (236 viraria shoryuken pelo frente segurado do avanco)
	var ai_esp = nova_ai(2)
	ai_esp.pressure_chance = 1.0
	var ctx_forte := {"self_hit_confirmed": true, "self_attacking": true,
		"self_tier": 2, "target_hurt": true}
	var d_esp = ai_esp.decide(130.0, 1.0, false, INF, false, ctx_forte)
	var saiu_especial := false
	for i in 12:
		var d: Dictionary = ai_esp.tick(130.0, 1.0, false, INF, false, ctx_forte)
		if d["action"] == "kick_light" and d["direction"].x == -1.0:
			saiu_especial = true
	check(d_esp["direction"] == Vector2(0, 1) and saiu_especial,
		"forte conectado confirma pro Tatsumaki (214+LK enfileirado)")

	# --- Sem hit-confirm nao ha follow-up de combo ---
	var ai_sem = nova_ai(2)
	ai_sem.pressure_chance = 1.0
	ai_sem.throw_chance = 0.0
	var d_sem = ai_sem.decide(130.0, 1.0, false, INF, true,
		{"self_hit_confirmed": false, "self_attacking": true, "self_tier": 1})
	check(d_sem["action"] != "" or d_sem["direction"].x == 1.0,
		"sem hit-confirm a IA nao finge combo (pressao normal)")

	# --- Tick detecta a janela de combo sem esperar a decisao ---
	var ai_tick = nova_ai(2)
	ai_tick.pressure_chance = 1.0
	var confirmou := false
	for i in 10:
		var d: Dictionary = ai_tick.tick(130.0, 1.0, false, INF, false, ctx_leve)
		if d["action"] in ["punch_heavy", "kick_heavy"]:
			confirmou = true
			break
	check(confirmou, "tick confirma combo na janela (atraso curto no Dificil)")

	# --- Throw contra bloqueador a queima-roupa, com cooldown ---
	var ai_throw = nova_ai(2)
	ai_throw.throw_chance = 1.0
	var ctx_block := {"target_blocking": true}
	var d_throw = ai_throw.decide(120.0, 1.0, false, INF, true, ctx_block)
	check(eh_throw(d_throw), "contra bloqueador de perto a IA tenta throw LK+HP")
	var d_throw2 = ai_throw.decide(120.0, 1.0, false, INF, true, ctx_block)
	check(not eh_throw(d_throw2), "throw tem cooldown (sem spam de grab)")
	var ai_throw_longe = nova_ai(2)
	ai_throw_longe.throw_chance = 1.0
	check(not eh_throw(ai_throw_longe.decide(200.0, 1.0, false, INF, true, ctx_block)),
		"fora do alcance do throw nao tenta grab")

	# --- Punish de recovery: forte de perto, dash+golpe de media ---
	var ai_pun = nova_ai(2)
	ai_pun.pressure_chance = 1.0
	var ctx_rec := {"target_recovery": true, "target_attacking": true}
	var d_pun = ai_pun.decide(130.0, 1.0, true, INF, true, ctx_rec)
	check(d_pun["action"] in ["punch_heavy", "kick_heavy"],
		"recovery ao alcance vira punish forte (%s)" % d_pun["action"])
	var ai_pun_media = nova_ai(2)
	ai_pun_media.pressure_chance = 1.0
	var d_pm = ai_pun_media.decide(300.0, 1.0, true, INF, true, ctx_rec)
	var actions_pm: Array = d_pm.get("actions", [])
	check("punch_light" in actions_pm and "kick_light" in actions_pm,
		"recovery a media distancia: dash pra entrar punindo")
	var ai_pun_longe = nova_ai(2)
	ai_pun_longe.pressure_chance = 1.0
	ai_pun_longe.special_chance = 0.0
	ai_pun_longe.advance_chance = 0.0
	var d_pl = ai_pun_longe.decide(600.0, 1.0, true, INF, true, ctx_rec)
	check(d_pl["action"] == "" and d_pl["direction"].x == 1.0,
		"recovery longe demais nao vira punish no vazio (avanca)")

	# --- Alcance real: entre 150-190 poke baixo, nunca normal em pe ---
	var ai_poke = nova_ai(2)
	var d_poke = ai_poke.decide(175.0, 1.0, false)
	check(d_poke["action"] == "kick_light" and d_poke["direction"].y == 1.0,
		"a 175px poke baixo agachado (alcance real), sem whiff em pe")

	# --- Hadouken so de longe: media distancia avanca, nao solta ---
	var ai_had = nova_ai(2)
	ai_had.special_chance = 1.0
	ai_had.advance_chance = 0.0
	var d_had = ai_had.decide(400.0, 1.0, false)
	check(d_had["direction"] == Vector2(1, 0) and d_had["action"] == "",
		"a media distancia nao solta hadouken punivel (avanca)")
	var ai_had_longe = nova_ai(2)
	ai_had_longe.special_chance = 1.0
	ai_had_longe.advance_chance = 0.0
	var d_hl = ai_had_longe.decide(900.0, 1.0, false)
	check(d_hl["direction"] == Vector2(-1, 1),
		"de longe o especial continua saindo (espera down-back + 236)")

	# --- Oponente no canto: nao recua nem no Facil ---
	var ai_canto = nova_ai(0)
	ai_canto.aggression = 0.0
	var d_canto = ai_canto.decide(130.0, 1.0, false, INF, true,
		{"target_cornered": true})
	check(d_canto["direction"].x == 1.0,
		"oponente no canto: IA mantem posicao em vez de recuar")

	# --- Dodge pra frente atravessa blast (reacao, nao so block) ---
	var ai_dodge = nova_ai(2)
	ai_dodge.block_chance = 1.0
	ai_dodge.dodge_chance = 1.0
	var d_dodge: Dictionary = {}
	for i in 20:
		d_dodge = ai_dodge.tick(900.0, 1.0, false, 600.0 - i * 15.0)
		if d_dodge.has("actions"):
			break
	check(d_dodge.get("actions", []) == ["punch_light", "kick_heavy"],
		"reacao a projetil pode virar dodge LP+HK pra frente")

	# --- Throw contra quem segura tras (carregando blast) ---
	var ai_throw_back = nova_ai(2)
	ai_throw_back.throw_chance = 1.0
	var d_throw_back = ai_throw_back.decide(120.0, 1.0, false, INF, true,
		{"target_holding_back": true})
	check(d_throw_back.get("actions", []) == ["kick_light", "punch_heavy"],
		"throw contra oponente segurando tras a queima-roupa")

	# --- Dash de avanco emenda segurando frente (Run) ---
	var ai_run = nova_ai(2)
	ai_run.advance_chance = 1.0
	ai_run.special_chance = 0.0
	var d_dash = ai_run.decide(800.0, 1.0, false, INF, true)
	check(d_dash.get("actions", []) == ["punch_light", "kick_light"],
		"de longe avanca de dash")
	var d_run = ai_run.tick(700.0, 1.0, false, INF, true)
	check(d_run["direction"] == Vector2(1, 0) and d_run["action"] == "",
		"apos o dash segura frente pra emendar no Run")

	# --- Zoner de perto nao vira pressionador: poke ou recua ---
	var ai_zoner = nova_ai(2)
	ai_zoner.apply_personality(load("res://data/characters/zoner.tres"))
	var zoner_ok := true
	for i in 30:
		var dz = ai_zoner.decide(120.0, -1.0, false, INF, true)
		if dz["action"] not in ["punch_light", ""]:
			zoner_ok = false
	check(zoner_ok, "zoner de perto so pokeia leve ou recua pra carregar")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE AI PRESSURE OK" if falhas == 0 else "TESTE AI PRESSURE FALHOU")
	quit(1 if falhas else 0)
