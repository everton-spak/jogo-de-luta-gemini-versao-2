extends SceneTree
# Pacote 3 de ajuste do Zoner (aprovado pelo Everton em 2026-12-16):
# counter-hit do Zoner 1.5x -> 1.25x e peso do triangulo de
# arquetipos 0.5 -> 0.35 (vantagem Zoner x Balanced +8,5% -> ~+6%;
# espelho continua 1.0). Blast, hadouken, chip, IA e comandos
# intactos; pacote 1 (ritmo) nao aplicado.
# godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote3.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _set_override(fighter, direction: Vector2, action: String = "") -> void:
	var inp = fighter.get_component("InputComponent")
	if not inp:
		return
	inp.override_active = true
	inp.override_direction = direction
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list.clear()
	inp.override_just_released_list.clear()
	if action != "":
		inp.override_just_pressed = action

func _frames(p1, p2, n: int) -> void:
	for i in n:
		_set_override(p1, Vector2.ZERO)
		_set_override(p2, Vector2.ZERO)
		await physics_frame
		SimClock.advance(1.0 / 60.0)

func _init() -> void:
	# --- Valores travados (puros, sem cena) ---
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(zoner != null and zoner.counter_hit_multiplier == 1.25,
		"counter-hit do zoner = 1.25 (pacote 3)")
	check(balanced != null and balanced.counter_hit_multiplier == 1.0,
		"balanced sem counter-hit especial")
	check(absf(CharacterData.TRIANGLE_WEIGHT - 0.35) < 0.0001,
		"peso do triangulo = 0.35 (pacote 3)")
	# Liquido Zoner x Balanced = 0.17; 1 + 0.35 * 0.17 = 1.0595.
	check(absf(zoner.damage_multiplier_vs(balanced) - 1.0595) < 0.0001,
		"triangulo zoner x balanced = 1.0595 (+5,95%%)")
	check(absf(balanced.damage_multiplier_vs(zoner) - 0.9405) < 0.0001,
		"triangulo balanced x zoner = 0.9405 (-5,95%%)")
	check(zoner.damage_multiplier_vs(zoner) == 1.0,
		"espelho zoner = 1.0")
	check(balanced.damage_multiplier_vs(balanced) == 1.0,
		"espelho balanced = 1.0")

	# --- Cena: counter-hit do Zoner (P2) no Balanced (P1) atacando ---
	SimClock.enable_virtual(0)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
		SimClock.advance(1.0 / 60.0)
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	mm.confirm_selection()
	for i in 600:
		if mm.phase == mm.Phase.FIGHTING:
			break
		await _frames(p1, p2, 1)
	check(mm.phase == mm.Phase.FIGHTING, "partida entra em FIGHTING")
	await _frames(p1, p2, 30)

	var hurt1 = p1.get_component("HurtboxComponent")
	var hit2 = p2.get_component("HitboxComponent")
	var hp1 = p1.get_component("HealthComponent")
	hit2.damage = 100
	hit2.is_throw = false

	# P1 solta soco leve; espera a tag Attacking e acerta no meio.
	var fsm1 = p1.get_component("StateMachine")
	var atacando := false
	for i in 60:
		_set_override(p1, Vector2.ZERO, "punch_light" if i == 0 else "")
		_set_override(p2, Vector2.ZERO)
		await physics_frame
		SimClock.advance(1.0 / 60.0)
		if "Attacking" in fsm1.get_tags():
			atacando = true
			break
	check(atacando, "P1 entra em Attacking com punch_light")
	hp1.heal(hp1.max_health)
	var hp_antes: int = hp1.current_health
	hurt1._process_strike(hit2, null)
	var dano_counter: int = hp_antes - hp1.current_health
	check(hurt1.last_counter_hit, "hit durante ataque do P1 e counter-hit")
	# 1.0595 (triangulo) x 1.25 (counter) = 1.324375; 100 -> 132.
	check(absf(hurt1.last_damage_multiplier - 1.324375) < 0.0001,
		"multiplicador counter = 1.324375 (triangulo x 1.25)")
	check(dano_counter == 132,
		"dano counter de 100 = 132 (%d)" % dano_counter)

	# Controle sem counter: P1 neutro, so o triangulo novo.
	for i in 600:
		var tags = fsm1.get_tags()
		if not ("Hurt" in tags or "Attacking" in tags):
			break
		await _frames(p1, p2, 1)
	var combo = p1.get_component("ScalingComboComponent")
	if combo and combo.has_method("reset_combo"):
		combo.reset_combo()
	hp1.heal(hp1.max_health)
	hp_antes = hp1.current_health
	hurt1._process_strike(hit2, null)
	var dano_neutro: int = hp_antes - hp1.current_health
	check(not hurt1.last_counter_hit
		and absf(hurt1.last_damage_multiplier - 1.0595) < 0.0001,
		"sem counter: multiplicador = 1.0595 (so triangulo)")
	check(dano_neutro == 106,
		"dano neutro de 100 = 106 (%d)" % dano_neutro)

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE ZONER PACOTE3 OK" if falhas == 0 else "TESTE ZONER PACOTE3 FALHOU")
	quit(1 if falhas else 0)
