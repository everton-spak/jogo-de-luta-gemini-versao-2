extends SceneTree
# Determinismo etapa 4 (ideia do DARKLINGS, aprovada pelo Everton
# em 2026-12-21 com online como meta): fisica propria em ponto
# fixo. Sem corpo/area/shape da engine no nucleo: posicao e
# velocidade inteiras (1024 subpixels/px), integracao simultanea
# dos dois lutadores, pushbox simetrico e deteccao AABB/circulo
# propria no SimPhysics. Prova central: partida mirror gravada e
# re-simulada com inputs espelhados e lados trocados gera hash
# espelhado identico frame a frame (a assimetria de ordem do
# slide+pushbox que quebrava o espelho na etapa 0+1 fechou).
# Rode com --fixed-fps pra simular rapido:
# godot --headless --fixed-fps 60 --path . --script res://tests/test_fisica_fixa.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const SimPhysicsScript := preload("res://components/game/SimPhysics.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func esperar(frames: int) -> void:
	for i in frames:
		await physics_frame

func override_zero(fighter) -> void:
	var inp = fighter.get_component("InputComponent")
	inp.override_active = true
	inp.override_direction = Vector2.ZERO
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list = []
	inp.override_just_released_list = []

func _init() -> void:
	# --- Trava estatica: engine fora do nucleo de simulacao ---
	var fighter_src := FileAccess.get_file_as_string("res://player/Fighter.gd")
	check("extends Node2D" in fighter_src,
		"Fighter e Node2D (exibicao), nao corpo fisico da engine")
	var nucleo := ""
	for path in ["res://player/Fighter.gd",
			"res://components/game/SimPhysics.gd",
			"res://components/box/BoxComponent.gd",
			"res://components/box/HitBoxComponent.gd",
			"res://components/box/HurtBoxComponent.gd",
			"res://components/box/ThrowHurtBox.gd",
			"res://components/box/ProximityBox.gd",
			"res://components/fsm_attack/Attacks/special_attack/Hadouken/HadoukenProjectile.gd",
			"res://scenes/player.tscn", "res://scenes/cenario.tscn",
			"res://scenes/hadouken_projectile.tscn"]:
		nucleo += FileAccess.get_file_as_string(path)
	for proibido in ["move_and_slide", "CharacterBody2D", "Area2D",
			"StaticBody2D", "CollisionShape2D", "area_entered"]:
		check(proibido not in nucleo,
			"nucleo sem " + proibido)

	# --- Unidade: ponto fixo e caixas ---
	var passo_pos: Array = SimPhysicsScript.integrate_axis(500 * 1024, 0)
	var passo_neg: Array = SimPhysicsScript.integrate_axis(-500 * 1024, 0)
	check(int(passo_pos[0]) == -int(passo_neg[0])
		and int(passo_pos[1]) == -int(passo_neg[1]),
		"integracao impar: passo(-v) == -passo(v) com resto negado")
	var soma := 0
	var resto := 0
	for i in 60:
		var passo: Array = SimPhysicsScript.integrate_axis(500 * 1024, resto)
		soma += int(passo[0])
		resto = int(passo[1])
	check(soma == 500 * 1024 and resto == 0,
		"60 ticks a 500px/s andam exatamente 500px (resto acumulado)")
	var caixa_a: Array = SimPhysicsScript.aabb(Vector2i(0, 0),
		Vector2i(100 * 1024, 100 * 1024))
	var encostada: Array = SimPhysicsScript.aabb(Vector2i(100 * 1024, 0),
		Vector2i(100 * 1024, 100 * 1024))
	var sobreposta: Array = SimPhysicsScript.aabb(
		Vector2i(100 * 1024 - 1, 0), Vector2i(100 * 1024, 100 * 1024))
	check(not SimPhysicsScript.aabb_overlaps(caixa_a, encostada),
		"AABB encostada na borda nao sobrepoe")
	check(SimPhysicsScript.aabb_overlaps(caixa_a, sobreposta),
		"AABB com 1 subpixel de overlap sobrepoe")
	check(not SimPhysicsScript.circle_overlaps_aabb(
		Vector2i(200 * 1024, 0), 50 * 1024, caixa_a)
		and SimPhysicsScript.circle_overlaps_aabb(
			Vector2i(99 * 1024, 0), 50 * 1024, caixa_a),
		"circulo-AABB inteiro separa longe e perto")

	# --- Cena: chao, parede, pushbox, proximity, hitbox ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await esperar(12)
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	mm.set_training_mode(true)
	await esperar(3)
	override_zero(p1)
	override_zero(p2)

	p1.set_sim_position(Vector2(600, 800))
	p1.velocity = Vector2(0, 900)
	p2.set_sim_position(Vector2(1400, 920))
	p2.velocity = Vector2.ZERO
	await esperar(30)
	check(p1.sim_pos.y == 920 * 1024 and p1.is_on_floor()
		and p1.sim_vel.y == 0,
		"queda pousa na geometria exata do chao (y=920, on_floor)")

	p1.set_sim_position(Vector2(200, 920))
	for i in 30:
		p1.velocity = Vector2(-800, 0)
		await esperar(1)
	check(p1.sim_pos.x == SimPhysicsScript.to_fixed(42.5) and p1.is_on_wall(),
		"parede esquerda para em x=42.5 com on_wall (x=%.3f)" % p1.global_position.x)

	# Pushbox simetrico: overlap de 20px sai 10/10 exatos.
	p1.set_sim_position(Vector2(920, 920))
	p2.set_sim_position(Vector2(1010, 920))
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	await esperar(3)
	check(p2.sim_pos.x - p1.sim_pos.x == 110 * 1024
		and p1.sim_pos.x + p2.sim_pos.x == 2 * 965 * 1024,
		"pushbox separa 110px exatos sem deslocar o ponto medio (%d/%d)" % [
			p1.sim_pos.x, p2.sim_pos.x])

	# Proximity entered/exited pela deteccao propria.
	p1.set_sim_position(Vector2(700, 920))
	p2.set_sim_position(Vector2(900, 920))
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	await esperar(3)
	var prox = p1.get_component("ProximityBoxComponent")
	check(prox.is_target_near, "proximity detecta oponente a 200px")
	p2.set_sim_position(Vector2(1300, 920))
	await esperar(3)
	check(not prox.is_target_near, "proximity perde oponente a 600px")

	# Hitbox AABB: borda encostada nao acerta, 1px de overlap acerta.
	p1.set_sim_position(Vector2(900, 920))
	p2.set_sim_position(Vector2(1100, 920))
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	var hp2 = p2.get_component("HealthComponent")
	hp2.heal(hp2.max_health)
	var hit = p1.get_component("HitboxComponent")
	hit.damage = 10
	hit.is_throw = false
	hit.box_offset = Vector2(100, -22.75)
	hit.box_size = Vector2(75, 30)
	hit.enable_box()
	await esperar(5)
	check(hp2.current_health == hp2.max_health,
		"hitbox encostada na borda da hurtbox nao acerta")
	hit.box_offset = Vector2(101, -22.75)
	await esperar(5)
	check(hp2.current_health < hp2.max_health,
		"hitbox com 1px de overlap acerta (HP %d)" % hp2.current_health)
	hit.disable_box()
	hp2.heal(hp2.max_health)

	# --- Espelho de partida inteira ---
	var sim = BalanceSim.new()
	root.add_child(sim)
	sim.setup(cena)
	await sim.wait_frames(3)
	var gravada: Dictionary = await sim.run_match(0, 0, 12345, 2, 2, true)
	var inputs: Array = gravada["inputs"]
	var hashes: Array = gravada["hashes"]
	check(inputs.size() >= 1800,
		"partida mirror gravada tem 1800+ frames (%d)" % inputs.size())
	var espelhados: Array = []
	for frame in inputs:
		espelhados.append({
			"p1": _espelhar_input(frame["p2"]),
			"p2": _espelhar_input(frame["p1"]),
		})
	var replay_espelho: Dictionary = await sim.run_replay(
		0, 0, espelhados, 2, true)
	var hashes_espelho: Array = replay_espelho["hashes"]
	var primeira_div := -1
	for i in mini(hashes.size(), hashes_espelho.size()):
		if hashes[i] != hashes_espelho[i]:
			primeira_div = i
			break
	if primeira_div >= 0:
		print("espelho diverge no frame ", primeira_div)
		print("original: ", gravada["snapshots"][primeira_div])
		print("espelho:  ", replay_espelho["snapshots"][primeira_div])
	check(primeira_div == -1 and hashes_espelho.size() == hashes.size(),
		"espelho: hash espelhado identico frame a frame (%d frames)" % hashes.size())
	check(int(replay_espelho["p1_wins"]) == int(gravada["p2_wins"])
		and int(replay_espelho["p2_wins"]) == int(gravada["p1_wins"]),
		"espelho: vitorias trocadas (%d-%d -> %d-%d)" % [
			gravada["p1_wins"], gravada["p2_wins"],
			replay_espelho["p1_wins"], replay_espelho["p2_wins"]])

	SimClock.disable_virtual()
	print("TESTE FISICA FIXA: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)

func _espelhar_input(inp: Dictionary) -> Dictionary:
	var dir: Vector2 = inp["dir"]
	return {"dir": Vector2(-dir.x, dir.y), "action": inp["action"],
		"actions": (inp["actions"] as Array).duplicate()}
