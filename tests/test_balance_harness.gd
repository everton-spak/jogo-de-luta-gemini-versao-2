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
	# --- SimClock: desligado = contador de frames; ligado = exato ---
	SimClock.disable_virtual()
	var esperado := int(Engine.get_physics_frames() * 1000.0 / 60.0)
	check(absi(SimClock.now_msec() - esperado) <= 17,
		"SimClock desligado deriva dos frames de fisica, sem parede")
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


	# --- Wilson 95% + fingerprint (STICKBLADE ARENA) ---
	var w := BalanceSim.wilson_interval(44, 80)
	check(absf(w.x - 0.441) < 0.002 and absf(w.y - 0.654) < 0.002,
		"Wilson 44/80 ~= [44,1%%, 65,4%%] (%s)" % str(w))
	var w0 := BalanceSim.wilson_interval(0, 20)
	check(w0.x == 0.0 and w0.y > 0.1 and w0.y < 0.2,
		"Wilson 0/20 comeca em 0 e nao colapsa (%s)" % str(w0))
	var wn := BalanceSim.wilson_interval(20, 20)
	check(wn.y == 1.0 and wn.x > 0.8 and wn.x < 0.9,
		"Wilson 20/20 termina em 1 e nao colapsa (%s)" % str(wn))
	check(BalanceSim.wilson_interval(0, 0) == Vector2(0.0, 1.0),
		"Wilson n=0 devolve intervalo inteiro")
	var w_pequeno := BalanceSim.wilson_interval(3, 4)
	check(w_pequeno.y - w_pequeno.x > 0.5,
		"Wilson amostra pequena tem intervalo largo (%s)" % str(w_pequeno))
	check(BalanceSim.format_rate(44, 36) == "55,0% [44,1%-65,4%] (44-36)",
		"format_rate legivel: " + BalanceSim.format_rate(44, 36))
	var fp1 := BalanceSim.measurement_fingerprint(12345, 2, 20, 2)
	var fp2 := BalanceSim.measurement_fingerprint(12345, 2, 20, 2)
	check(fp1 == fp2 and fp1.length() == 16,
		"fingerprint estavel na mesma medicao (%s)" % fp1)
	var zoner_path := "res://data/characters/zoner.tres"
	var zoner_txt := FileAccess.get_file_as_string(zoner_path)
	var fp_alterado := BalanceSim.measurement_fingerprint(12345, 2, 20, 2,
		{zoner_path: zoner_txt.replace("950", "951")})
	check(fp_alterado != fp1,
		"fingerprint muda ao alterar vida do Zoner em copia de teste")
	check(BalanceSim.measurement_fingerprint(777, 2, 20, 2) != fp1,
		"fingerprint muda com a seed da rodada")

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
	check("fingerprint da medicao:" in relatorio
		and "Wilson 95%" in relatorio and "[" in relatorio,
		"relatorio traz fingerprint e intervalo de Wilson")
	check("balanced (P1) x zoner (P2)" in relatorio
		and "zoner (P1) x balanced (P2)" in relatorio
		and "win rate por personagem" in relatorio,
		"relatorio traz confrontos dos dois lados e win rate")

	# --- Matriz completa automatica (TOKKEN) ---
	var roster_paths := BalanceSim.discover_roster_paths()
	check(roster_paths.size() == 2
		and "balanced.tres" in String(roster_paths[0])
		and "zoner.tres" in String(roster_paths[1]),
		"matriz descobre roster em data/characters/*.tres: %s" % str(roster_paths))
	var seis := BalanceSim.matrix_matchups(6)
	var direcionados := {}
	var mirrors := 0
	for par in seis:
		direcionados["%d-%d" % [int(par[0]), int(par[1])]] = true
		if int(par[0]) == int(par[1]): mirrors += 1
	check(seis.size() == 36 and direcionados.size() == 36 and mirrors == 6,
		"roster de 6 gera 36 confrontos direcionados, 6 mirrors")
	check(BalanceSim.balance_flag(10, 20, false).begins_with("OK")
		and BalanceSim.balance_flag(9, 20, false).begins_with("OK")
		and BalanceSim.balance_flag(11, 20, false).begins_with("OK"),
		"faixa 45-55% inclui as bordas")
	check(BalanceSim.balance_flag(16, 20, false).begins_with("FORA")
		and BalanceSim.balance_flag(4, 20, false).begins_with("FORA"),
		"fora da faixa 45-55% e sinalizado dos dois lados")
	check(BalanceSim.balance_flag(19, 20, true).begins_with("MIRROR FORA")
		and BalanceSim.balance_flag(10, 20, true).begins_with("MIRROR ok"),
		"mirror sinalizado a parte como assimetria de lado")
	check(BalanceSim.matrix_match_seed(12345, 2, 3)
		== BalanceSim.matrix_match_seed(12345, 2, 3)
		and BalanceSim.matrix_match_seed(12345, 2, 3)
		!= BalanceSim.matrix_match_seed(12345, 3, 3),
		"seed da matriz deterministica por confronto e partida")
	var matriz: Dictionary = await sim.run_matrix(1, 12345, 2, 1)
	var tabela := sim.format_matrix_report(matriz)
	check((matriz["roster"] as Array).size() == 2
		and (matriz["matchups"] as Array).size() == 4
		and "MATRIZ COMPLETA" in tabela
		and "fingerprint da medicao:" in tabela
		and "sinalizacao" in tabela
		and "confrontos sinalizados fora da faixa:" in tabela,
		"matriz roda roster atual e tabela traz fingerprint e sinalizacao")
	var matriz2: Dictionary = await sim.run_matrix(1, 12345, 2, 1)
	var placares_iguais := true
	for i in (matriz["matchups"] as Array).size():
		var a: Dictionary = matriz["matchups"][i]
		var b: Dictionary = matriz2["matchups"][i]
		if int(a["p1_match_wins"]) != int(b["p1_match_wins"]) \
				or int(a["p2_match_wins"]) != int(b["p2_match_wins"]) \
				or int(a["fight_frames"]) != int(b["fight_frames"]):
			placares_iguais = false
	check(placares_iguais, "matriz mesma seed reproduz placares e frames")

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
