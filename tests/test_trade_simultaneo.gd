extends SceneTree
# Resolucao simultanea de hits (correcao aprovada em 2026-12-17):
# LP simultaneo dos dois lados vira trade (os dois tomam dano), nas
# duas ordens de processamento; unilateral e bloqueio nao mudam;
# strike vence throw no mesmo frame; throw x throw vira tech dos
# dois; double KO zera os dois.
# godot --headless --path . --script res://tests/test_trade_simultaneo.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func hp(f) -> int:
	return f.get_component("HealthComponent").current_health

func resetar(p1, p2) -> void:
	for f in [p1, p2]:
		var h = f.get_component("HealthComponent")
		h.heal(h.max_health)
		f.velocity = Vector2.ZERO
		f.root_fsm.change_state("IdleState", {})
	p1.global_position = Vector2(900, 920)
	p2.global_position = Vector2(1010, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO

func esperar(frames: int) -> void:
	for i in frames:
		await physics_frame

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await esperar(12)
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	mm.set_training_mode(true)
	await esperar(3)
	# Mirror Balanced x Balanced: mesma vida (1000) e triangulo 1.0,
	# pra dano do trade ser comparavel dos dois lados.
	var balanced = load("res://data/characters/balanced.tres")
	p1.apply_character(balanced)
	p2.apply_character(balanced)

	# --- Trade: LP simultaneo, ordem normal (P1 processa primeiro) ---
	resetar(p1, p2)
	await esperar(3)
	p1.root_fsm.change_state("StandLightPunch", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	check(hp(p1) < 1000 and hp(p2) < 1000,
		"trade LP simultaneo: os dois tomam dano (P1 %d, P2 %d)" % [hp(p1), hp(p2)])
	check(hp(p1) == hp(p2),
		"trade LP simultaneo: dano igual dos dois lados (%d x %d)" % [hp(p1), hp(p2)])

	# --- Trade com ordem de processamento invertida (P2 primeiro) ---
	resetar(p1, p2)
	await esperar(3)
	p2.process_physics_priority = -10
	p1.root_fsm.change_state("StandLightPunch", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	p2.process_physics_priority = 0
	check(hp(p1) < 1000 and hp(p2) < 1000 and hp(p1) == hp(p2),
		"trade com P2 processando primeiro: os dois tomam dano igual (%d x %d)" % [hp(p1), hp(p2)])

	# --- Unilateral continua igual: so P1 bate ---
	resetar(p1, p2)
	await esperar(3)
	p1.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	check(hp(p2) < 1000 and hp(p1) == 1000,
		"unilateral: so o defensor toma dano (P1 %d, P2 %d)" % [hp(p1), hp(p2)])

	# --- Bloqueio simultaneo nao vira hit: dummy bloqueando, LP do P1 ---
	resetar(p1, p2)
	mm.dummy_mode = 2
	mm._apply_dummy_override()
	await esperar(3)
	p1.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	check(hp(p2) == 1000 and hp(p1) == 1000,
		"bloqueio: LP bloqueado nao tira vida (chip 0) (P1 %d, P2 %d)" % [hp(p1), hp(p2)])
	mm.dummy_mode = 0
	mm._apply_dummy_override()

	# --- Strike vence throw no mesmo frame ---
	resetar(p1, p2)
	await esperar(3)
	p1.root_fsm.change_state("NormalThrowState", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	check(hp(p1) < 1000 and hp(p2) == 1000,
		"strike x throw: arremessador apanha, defensor nao e agarrado (P1 %d, P2 %d)" % [hp(p1), hp(p2)])

	# --- Throw sozinho continua agarrando ---
	resetar(p1, p2)
	await esperar(3)
	p1.root_fsm.change_state("NormalThrowState", {})
	await esperar(60)
	check(hp(p2) < 1000 and hp(p1) == 1000,
		"throw sozinho: grab aplica dano (P1 %d, P2 %d)" % [hp(p1), hp(p2)])

	# --- Throw x throw simultaneo: tech dos dois, sem dano ---
	resetar(p1, p2)
	await esperar(3)
	p1.root_fsm.change_state("NormalThrowState", {})
	p2.root_fsm.change_state("NormalThrowState", {})
	await esperar(60)
	check(hp(p1) == 1000 and hp(p2) == 1000,
		"throw x throw: os dois escapam sem dano (P1 %d, P2 %d)" % [hp(p1), hp(p2)])

	# --- Double KO: os dois com pouca vida, LP simultaneo ---
	resetar(p1, p2)
	await esperar(3)
	for f in [p1, p2]:
		f.get_component("HealthComponent").current_health = 30
	p1.root_fsm.change_state("StandLightPunch", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	await esperar(45)
	check(hp(p1) == 0 and hp(p2) == 0,
		"double KO: os dois zeram no trade (P1 %d, P2 %d)" % [hp(p1), hp(p2)])
	check("KO" in p1.root_fsm.get_tags() and "KO" in p2.root_fsm.get_tags(),
		"double KO: os dois entram em KO (MatchManager declara empate)")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE TRADE SIMULTANEO OK" if falhas == 0 else "TESTE TRADE SIMULTANEO FALHOU")
	quit(1 if falhas else 0)
