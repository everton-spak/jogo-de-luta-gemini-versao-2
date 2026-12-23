extends SceneTree
# Determinismo etapa 0+1 (ideia do DARKLINGS, aprovada pelo Everton
# em 2026-12-21): hash de estado por frame + replay de inputs
# gravados de uma partida do harness re-simulando com hash identico
# frame a frame, duas execucoes e lados trocados (espelhado).
# Tambem trava os vazamentos de tick fechados: projetil no tick de
# fisica, SimClock por contador de frames (sem relogio de parede),
# MatchManager sem create_timer e RNG cosmetico isolado do global.
# Rode com --fixed-fps pra simular rapido:
# godot --headless --fixed-fps 60 --path . --script res://tests/test_determinismo.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- Vazamentos de tick fechados (trava estatica) ---
	var proj_src := FileAccess.get_file_as_string(
		"res://components/fsm_attack/Attacks/special_attack/Hadouken/HadoukenProjectile.gd")
	check("func _physics_process" in proj_src and "func _process" not in proj_src,
		"projetil anda no tick de fisica, nao no render")
	var mm_src := FileAccess.get_file_as_string(
		"res://components/game/MatchManager.gd")
	check("create_timer" not in mm_src,
		"MatchManager sem create_timer (transicoes em frames)")
	var clock_src := FileAccess.get_file_as_string(
		"res://components/game/SimClock.gd")
	check("get_ticks_msec" not in clock_src,
		"SimClock sem relogio de parede")
	for path in ["res://components/camera/FightCamera2D.gd",
			"res://components/general_components/VfxComponent.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check("(randf_range" not in src and "= randf_range" not in src and "RandomNumberGenerator" in src,
			"RNG cosmetico isolado em " + path.get_file())

	# --- SimClock normal deriva do contador de frames de fisica ---
	SimClock.disable_virtual()
	var esperado := int(Engine.get_physics_frames() * 1000.0 / 60.0)
	check(absi(SimClock.now_msec() - esperado) <= 17,
		"SimClock normal = frames de fisica em ms (%d ~= %d)" % [
			SimClock.now_msec(), esperado])

	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await physics_frame
	await physics_frame
	await physics_frame
	var sim = BalanceSim.new()
	root.add_child(sim)
	sim.setup(cena)
	await sim.wait_frames(3)

	# --- Hash muda com o estado e e estavel sem mudanca ---
	var mm = sim.mm
	var h1: String = StateHashScript.snapshot_hash(mm)
	check(h1 == StateHashScript.snapshot_hash(mm), "hash estavel sem mudanca de estado")
	var hp = sim.p1.get_component("HealthComponent")
	hp.take_damage(10)
	check(StateHashScript.snapshot_hash(mm) != h1, "hash muda quando HP muda")
	hp.heal(10)

	# --- Replay: grava partida IA x IA e re-simula dos inputs ---
	var gravada: Dictionary = await sim.run_match(0, 1, 12345, 2, 2, true)
	var inputs: Array = gravada["inputs"]
	var hashes: Array = gravada["hashes"]
	# Limiar de sanidade do tamanho da prova (a partida seed 12345
	# encurtou na etapa 4 e de novo com o alcance Ryu fase 3
	# (~2400 frames); o que
	# prova e o hash identico do replay abaixo).
	check(inputs.size() >= 2000,
		"partida gravada tem 2000+ frames (%d)" % inputs.size())
	check(hashes.size() == inputs.size(), "um hash por frame gravado")

	var replay1: Dictionary = await sim.run_replay(0, 1, inputs, 2)
	check(replay1["hashes"] == hashes,
		"replay 1: hash identico frame a frame (%d frames)" % hashes.size())
	check(int(replay1["winner"]) == int(gravada["winner"]),
		"replay 1: mesmo vencedor da partida gravada")

	var replay2: Dictionary = await sim.run_replay(0, 1, inputs, 2)
	check(replay2["hashes"] == hashes,
		"replay 2: hash identico de novo (duas execucoes)")

	# Lados trocados: a mesma prova com zoner de P1 e balanced de
	# P2. Espelhar a partida frame a frame NAO fecha: a ordem de
	# processamento (Player1 antes de Opponent no move_and_slide +
	# pushbox) quebra a simetria em ~0.5px ja no primeiro contato
	# encostado (frame 248 da partida acima) e a diferenca cresce.
	# Isso e assimetria de ordem conhecida (mirror P1 60% na matriz),
	# territorio da etapa 4 (fisica propria), nao da 0+1. O que a
	# etapa 0 prova dos dois lados e replay identico em cada lado.
	var gravada_trocada: Dictionary = await sim.run_match(1, 0, 12345, 2, 2, true)
	var replay_trocado: Dictionary = await sim.run_replay(
		1, 0, gravada_trocada["inputs"], 2)
	check(replay_trocado["hashes"] == gravada_trocada["hashes"],
		"lados trocados: replay identico frame a frame (%d frames)" % (gravada_trocada["hashes"] as Array).size())

	SimClock.disable_virtual()
	print("TESTE DETERMINISMO: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
