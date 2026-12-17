extends SceneTree
# IA avança e pula entre projéteis: dash pra frente (LP+LK) pra fechar
# distância quando não há projétil vindo, e pulo por cima como fração
# das reações a projétil (block continua majoritário). Sem cena:
# decide/tick puros. facing=-1 nos testes (frente = -1, trás = +1).
# godot --headless --path . --script res://tests/test_ai_advance_jump.gd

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
	ai.ai_aggression = 1.0 # isola avanco/pulo da personalidade
	ai.special_chance = 0.0 # isola avanço/pulo do especial
	ai.dodge_chance = 0.0 # dodge tem teste proprio (test_ai_pressure)
	return ai

func eh_dash(d: Dictionary) -> bool:
	var actions: Array = d.get("actions", [])
	return "punch_light" in actions and "kick_light" in actions

func _init() -> void:
	# --- Chances por nível: Difícil avança/pula mais, block majoritário ---
	var facil = nova_ai(0)
	var normal = nova_ai(1)
	var dificil = nova_ai(2)
	check(dificil.advance_chance > normal.advance_chance
		and normal.advance_chance > facil.advance_chance,
		"advance_chance cresce com o nivel (%.2f/%.2f/%.2f)" % [
			facil.advance_chance, normal.advance_chance, dificil.advance_chance])
	check(dificil.jump_over_chance > normal.jump_over_chance
		and normal.jump_over_chance > facil.jump_over_chance,
		"jump_over_chance cresce com o nivel (%.2f/%.2f/%.2f)" % [
			facil.jump_over_chance, normal.jump_over_chance,
			dificil.jump_over_chance])
	check(dificil.jump_over_chance < 0.5 and normal.jump_over_chance < 0.5
		and facil.jump_over_chance < 0.5,
		"block continua majoritario nas reacoes a projetil")

	# --- Dash de avanço de longe, com cooldown entre dashes ---
	var ai = nova_ai(2)
	ai.advance_chance = 1.0
	var d1 = ai.decide(900.0, -1.0, false)
	check(eh_dash(d1) and d1["direction"].x == -1.0,
		"IA avanca de dash (LP+LK) com oponente longe")
	var d2 = ai.decide(900.0, -1.0, false)
	check(not eh_dash(d2) and d2["direction"].x == -1.0,
		"sem dash repetido no cooldown, caminha pra frente")

	# --- Média distância (zoner em recovery): dash pra entrar ---
	var ai_media = nova_ai(2)
	ai_media.advance_chance = 1.0
	var d_media = ai_media.decide(400.0, -1.0, false)
	check(eh_dash(d_media), "IA avanca de dash na media distancia")

	# --- De perto não dasha: volta à pressão/punish existente ---
	var ai_perto = nova_ai(2)
	ai_perto.advance_chance = 1.0
	var d_perto = ai_perto.decide(150.0, -1.0, false)
	check(not eh_dash(d_perto) and d_perto["action"] in [
			"punch_light", "kick_light", "punch_heavy", "kick_heavy"],
		"de perto a IA pressiona com golpe (mix leve/baixo/forte), sem dash")

	# --- Zoner da IA não avança de dash (mantém distância) ---
	var ai_zoner = nova_ai(2)
	ai_zoner.apply_personality(load("res://data/characters/zoner.tres"))
	ai_zoner.advance_chance = 1.0
	var d_zoner = ai_zoner.decide(900.0, -1.0, false)
	check(not eh_dash(d_zoner), "Zoner da IA nao avanca de dash")

	# --- Pulo por cima: espera a janela e pula pra frente ---
	var ai_pulo = nova_ai(2)
	ai_pulo.block_chance = 1.0
	ai_pulo.jump_over_chance = 1.0
	var pulou_cedo := false
	for i in 20:
		var d: Dictionary = ai_pulo.tick(900.0, -1.0, false, 700.0)
		if d["direction"].y < 0.0:
			pulou_cedo = true
	check(not pulou_cedo, "IA nao pula com projetil longe demais (700px)")
	var pulou := false
	for i in 10:
		var d: Dictionary = ai_pulo.tick(900.0, -1.0, false, 400.0)
		if d["direction"] == Vector2(-1, -1):
			pulou = true
			break
	check(pulou, "IA pula pra frente por cima do projetil na janela (400px)")

	# --- A queima-roupa não pula: bloqueia ---
	var ai_perto_proj = nova_ai(2)
	ai_perto_proj.block_chance = 1.0
	ai_perto_proj.jump_over_chance = 1.0
	var pulou_perto := false
	var bloqueou_perto := false
	for i in 30:
		var d: Dictionary = ai_perto_proj.tick(900.0, -1.0, false, 200.0)
		if d["direction"].y < 0.0:
			pulou_perto = true
		if d["direction"].x == 1.0:
			bloqueou_perto = true
	check(not pulou_perto and bloqueou_perto,
		"projetil a queima-roupa (200px): bloqueia, nao pula")

	# --- Sem chance de pulo, reação é sempre block ---
	var ai_sem_pulo = nova_ai(2)
	ai_sem_pulo.block_chance = 1.0
	ai_sem_pulo.jump_over_chance = 0.0
	var bloqueou := false
	for i in 30:
		var d: Dictionary = ai_sem_pulo.tick(900.0, -1.0, false, 400.0)
		if d["direction"].x == 1.0:
			bloqueou = true
	check(bloqueou, "jump_over_chance 0: reacao a projetil e block")

	# --- Depois de bloquear, avança de dash entre projéteis ---
	var ai_avanca = nova_ai(2)
	ai_avanca.block_chance = 1.0
	ai_avanca.jump_over_chance = 0.0
	ai_avanca.advance_chance = 1.0
	for i in 20:
		ai_avanca.tick(900.0, -1.0, false, 400.0)
	var dashou := false
	for i in 10:
		var d: Dictionary = ai_avanca.tick(900.0, -1.0, false, INF)
		if eh_dash(d):
			dashou = true
			break
	check(dashou, "apos bloquear o projetil, IA avanca de dash")

	# --- Fora de neutro (blockstun/hitstun) não dasha nem pula ---
	var ai_stun = nova_ai(2)
	ai_stun.advance_chance = 1.0
	var d_stun = ai_stun.decide(900.0, -1.0, false, INF, false)
	check(not eh_dash(d_stun),
		"IA fora de neutro nao aperta LP+LK (dash seria consumido)")
	var ai_pulo_stun = nova_ai(2)
	ai_pulo_stun.block_chance = 1.0
	ai_pulo_stun.jump_over_chance = 1.0
	var pulou_stun := false
	for i in 30:
		var d: Dictionary = ai_pulo_stun.tick(900.0, -1.0, false, 400.0, false)
		if d["direction"].y < 0.0:
			pulou_stun = true
	check(not pulou_stun, "IA fora de neutro nao pula, bloqueia")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE AI ADVANCE JUMP OK" if falhas == 0 else "TESTE AI ADVANCE JUMP FALHOU")
	quit(1 if falhas else 0)
