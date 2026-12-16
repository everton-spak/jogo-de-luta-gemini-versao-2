extends SceneTree
# Harness de balanceamento IA x IA + fuzz de inputs (ideia do Iron
# Verdict): SimClock virtual, seed fixa na IA, partida CPU x CPU
# deterministica, round-robin com relatorio e fuzz curto sem
# violacoes. Rode com --fixed-fps pra simular rapido:
# godot --headless --fixed-fps 60 --path . --script res://tests/test_balance_harness.gd
const BalanceSim := preload("res://tools/balance_sim.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- SimClock: desligado = relogio real; ligado = avanca exato ---
	SimClock.disable_virtual()
	var antes := Time.get_ticks_msec()
	var relogio := SimClock.now_msec()
	check(relogio >= antes and relogio <= Time.get_ticks_msec(),
		"SimClock desligado le o relogio real")
	SimClock.enable_virtual(1000)
	SimClock.advance(0.5)
	SimClock.advance(0.25)
	check(SimClock.now_msec() == 1750, "SimClock virtual avanca exato (1750ms)")

	# --- Seed fixa na IA: mesma seed, mesmas decisoes ---
	var ai_a := AIInputComponent.new()
	ai_a.apply_level(2)
	ai_a.set_seed(42)
	var ai_b := AIInputComponent.new()
	ai_b.apply_level(2)
	ai_b.set_seed(42)
	var ai_c := AIInputComponent.new()
	ai_c.apply_level(2)
	ai_c.set_seed(43)
	var iguais := true
	var divergiu := false
	for i in 60:
		var dist := 150.0 + float((i * 37) % 700)
		var da: Dictionary = ai_a.decide(dist, 1.0, i % 3 == 0)
		var db: Dictionary = ai_b.decide(dist, 1.0, i % 3 == 0)
		var dc: Dictionary = ai_c.decide(dist, 1.0, i % 3 == 0)
		if da["direction"] != db["direction"] or da["action"] != db["action"]:
			iguais = false
		if da["direction"] != dc["direction"] or da["action"] != dc["action"]:
			divergiu = true
	check(iguais, "IA com mesma seed decide igual")
	check(divergiu, "IA com seed diferente diverge")

	# --- Cena + partida CPU x CPU deterministica ---
	SimClock.enable_virtual(0)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	var sim = BalanceSim.new()
	root.add_child(sim)
	await physics_frame
	await physics_frame
	await sim.wait_frames(12)
	sim.setup(cena)

	# Aquecimento: sai da selecao, pra as duas partidas medidas
	# partirem do mesmo caminho (start_new_match).
	await sim.run_match(0, 1, 1, 2, 1)
	var m1: Dictionary = await sim.run_match(0, 1, 777, 2, 1)
	var m2: Dictionary = await sim.run_match(0, 1, 777, 2, 1)
	check(not bool(m1["timed_out"]) and int(m1["rounds"]) >= 1,
		"partida IA x IA termina com round jogado")
	check(int(m1["winner"]) == int(m2["winner"]),
		"mesma seed, mesmo vencedor (%d)" % int(m1["winner"]))
	check(int(m1["fight_frames"]) == int(m2["fight_frames"]),
		"mesma seed, mesmos frames de luta (%d x %d)" % [
			int(m1["fight_frames"]), int(m2["fight_frames"])])
	check(int(m1["hp1"]) == int(m2["hp1"]) and int(m1["hp2"]) == int(m2["hp2"]),
		"mesma seed, mesmo HP final (%d x %d)" % [int(m1["hp1"]), int(m1["hp2"])])

	# --- Round-robin curto: 4 confrontos, relatorio completo ---
	var rr: Dictionary = await sim.run_round_robin(1, 12345, 2, 1)
	var matchups: Array = rr["matchups"]
	check(matchups.size() == 4, "round-robin tem 4 confrontos (2 lados + mirrors)")
	var somas_ok := true
	for agg in matchups:
		var soma := int(agg["p1_match_wins"]) + int(agg["p2_match_wins"]) \
			+ int(agg["draws"])
		if int(agg["matches"]) != 1 or soma != 1:
			somas_ok = false
	check(somas_ok, "cada confronto soma vitorias + empates = partidas")
	var relatorio := sim.format_report(rr)
	check("balanced (P1) x zoner (P2)" in relatorio
		and "zoner (P1) x balanced (P2)" in relatorio
		and "win rate por personagem" in relatorio,
		"relatorio traz confrontos dos dois lados e win rate")

	# --- Fuzz curto sem violacoes ---
	var fz: Dictionary = await sim.run_fuzz(1800, 999)
	check(int(fz["frames"]) == 1800, "fuzz roda os frames pedidos")
	check((fz["violations"] as Array).is_empty(),
		"fuzz curto sem violacoes %s" % str(fz["violations"]))

	SimClock.disable_virtual()
	check(not SimClock.is_virtual(), "SimClock desligado ao fim")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE BALANCE HARNESS OK" if falhas == 0 else "TESTE BALANCE HARNESS FALHOU")
	quit(1 if falhas else 0)
