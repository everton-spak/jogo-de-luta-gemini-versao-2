extends SceneTree
# Pacote 4 de ajuste do Zoner (aprovado pelo Everton em 2026-12-16):
# vida maxima por personagem no CharacterData; Zoner 1000 -> 900
# (pacote 4) e ajuste fino 900 -> 950 aprovado em 2026-12-18,
# Balanced continua 1000. Dano, ritmo, counter, triangulo, IA e
# comandos intactos.
# godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote4.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _health(fighter):
	return fighter.get_component("HealthComponent")

func _init() -> void:
	# --- Valores travados nos .tres ---
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(zoner != null and zoner.max_health == 950,
		"vida maxima do zoner = 950 (pacote 4 + ajuste fino)")
	check(balanced != null and balanced.max_health == 1000,
		"vida maxima do balanced = 1000 (intacta)")

	# --- Cena: selecao padrao P1 Balanced x P2 Zoner ---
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
		await physics_frame
		SimClock.advance(1.0 / 60.0)
	check(mm.phase == mm.Phase.FIGHTING, "partida entra em FIGHTING")

	var h1 = _health(p1)
	var h2 = _health(p2)
	check(h1.max_health == 1000 and h1.current_health == 1000,
		"balanced comeca 1000/1000 (atual %d/%d)" % [h1.current_health, h1.max_health])
	check(h2.max_health == 950 and h2.current_health == 950,
		"zoner comeca 950/950 (atual %d/%d)" % [h2.current_health, h2.max_health])

	# HUD le max_health do componente: barras com tetos diferentes,
	# percentual cheio dos dois lados.
	var hud = cena.get_node_or_null("FightHUD")
	if hud == null:
		hud = cena.find_child("FightHUD", true, false)
	check(hud != null, "FightHUD existe na cena")
	if hud:
		for i in 5:
			await physics_frame
			SimClock.advance(1.0 / 60.0)
		check(hud._p1_hp_bar.max_value == 1000.0 and hud._p2_hp_bar.max_value == 950.0,
			"barras do HUD com teto 1000 (P1) e 950 (P2)")

	# Trocar de personagem preserva a fracao de vida.
	h2.take_damage(475)
	check(h2.current_health == 475, "zoner a metade da vida (475/950)")
	p2.apply_character(balanced)
	check(h2.max_health == 1000 and h2.current_health == 500,
		"trocar pra balanced preserva fracao (500/1000, atual %d/%d)"
		% [h2.current_health, h2.max_health])
	p2.apply_character(zoner)
	check(h2.max_health == 950 and h2.current_health == 475,
		"voltar pro zoner preserva fracao (475/950, atual %d/%d)"
		% [h2.current_health, h2.max_health])

	# Curar ate o teto respeita o maximo do personagem.
	h2.heal(h2.max_health)
	check(h2.current_health == 950, "heal para no teto do zoner (950)")

	# KO ao zerar: died dispara e a vida nao passa de zero.
	var morreu := [false]
	h2.died.connect(func() -> void: morreu[0] = true)
	h2.take_damage(5000)
	check(h2.current_health == 0 and morreu[0],
		"dano fatal zera a vida e dispara died (KO)")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE ZONER PACOTE4 OK" if falhas == 0 else "TESTE ZONER PACOTE4 FALHOU")
	quit(1 if falhas else 0)
