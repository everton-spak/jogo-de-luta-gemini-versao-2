extends SceneTree
# Blueprint Fase F item 3: air dash (LP+LK no ar, uma vez por pulo),
# wall cling (gruda breve na parede) e wall jump (fuga do canto).
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _leaf_name(fighter) -> String:
	var leaf = fighter.root_fsm.get_active_leaf()
	return String(leaf.name) if leaf != null else "<null>"

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var buf1 = p1.get_component("InputBufferComponent")
	var inp1 = p1.get_component("InputComponent")
	var air_tags: Array[String] = ["Airborne", "Cancellable"]

	# --- Air dash: LP+LK no ar dispara, uma vez por pulo ---
	p1.global_position = Vector2(960, 600)
	p1.velocity = Vector2.ZERO
	p1.air_dash_used = false
	for i in 3:
		await physics_frame
	inp1.override_active = true
	inp1.override_direction = Vector2(1, 0)
	buf1.history._buffer.clear()
	buf1.history._add_to_buffer("punch_light")
	buf1.history._add_to_buffer("kick_light")
	var r_air = buf1.check_special_moves(air_tags)
	check(r_air.get("query", {}).get("type", "") == "air_dash", "LP+LK no ar gera air_dash")
	check(p1.air_dash_used, "air dash marcado como usado")
	p1.root_fsm.enter(r_air)
	check(_leaf_name(p1) == "AirDashState", "entrou no AirDashState (veio %s)" % _leaf_name(p1))
	check(p1.velocity.x > 0.0 and p1.velocity.y == 0.0, "air dash horizontal sem gravidade (vx=%.0f vy=%.0f)" % [p1.velocity.x, p1.velocity.y])
	# Segunda tentativa no mesmo pulo nao sai.
	buf1.history._add_to_buffer("punch_light")
	buf1.history._add_to_buffer("kick_light")
	var r_air2 = buf1.check_special_moves(air_tags)
	check(r_air2.get("query", {}).get("type", "") != "air_dash", "segundo air dash no mesmo pulo nao sai")

	# --- Pouso reseta o air dash ---
	buf1.history._buffer.clear()
	inp1.override_direction = Vector2.ZERO
	p1.global_position = Vector2(960, 920)
	p1.velocity = Vector2.ZERO
	for i in 20:
		await physics_frame
		if p1.is_on_floor():
			break
	for i in 5:
		await physics_frame
	check(p1.is_on_floor(), "pousou no chao")
	check(not p1.air_dash_used, "air dash resetado ao pousar (leaf=%s)" % _leaf_name(p1))

	# --- Dash de chao continua LP+LK (composto intacto) ---
	buf1.history._buffer.clear()
	buf1.history._add_to_buffer("punch_light")
	buf1.history._add_to_buffer("kick_light")
	var ground_tags: Array[String] = ["Grounded", "Neutral"]
	var r_ground = buf1.check_special_moves(ground_tags)
	check(r_ground.get("query", {}).get("type", "") == "movement", "LP+LK no chao continua dash (veio %s floor=%s)" % [str(r_ground), str(p1.is_on_floor())])

	# --- Wall cling + wall jump no canto esquerdo ---
	p1.global_position = Vector2(60, 600)
	p1.velocity = Vector2(0, 300)
	p1.wall_cling_used = false
	inp1.override_direction = Vector2.ZERO
	buf1.history._buffer.clear()
	for i in 3:
		await physics_frame
	p1.velocity = Vector2(0, 300)
	check(p1.wall_side() == -1.0, "detecta parede esquerda no canto")
	inp1.override_direction = Vector2(-1, 0) # segurando em direcao a parede
	buf1.history._buffer.clear()
	# (buffer limpo depois da espera: nada dispara sozinho)
	var r_cling = buf1.check_special_moves(air_tags)
	check(r_cling.get("query", {}).get("type", "") == "wall_cling", "segurar pra parede no ar gera wall_cling")
	p1.root_fsm.enter(r_cling)
	check(_leaf_name(p1) == "WallClingState", "entrou no WallClingState (veio %s)" % _leaf_name(p1))
	check(p1.velocity.x == 0.0 and p1.velocity.y > 0.0 and p1.velocity.y < 300.0, "cling desliza devagar (vy=%.0f)" % p1.velocity.y)
	# Cima + longe da parede = wall jump pra fora do canto.
	inp1.override_direction = Vector2(1, -1)
	var r_wjump = buf1.check_special_moves(air_tags)
	check(r_wjump.get("query", {}).get("type", "") == "wall_jump", "cima+longe gera wall_jump")
	check(float(r_wjump.get("query", {}).get("dir_x", 0.0)) > 0.0, "wall jump aponta pra longe da parede esquerda")
	var x_antes: float = p1.global_position.x
	p1.root_fsm.enter(r_wjump)
	check(_leaf_name(p1) == "WallJumpState", "entrou no WallJumpState (veio %s)" % _leaf_name(p1))
	check(p1.velocity.x > 0.0 and p1.velocity.y < 0.0, "wall jump sobe pra fora (vx=%.0f vy=%.0f)" % [p1.velocity.x, p1.velocity.y])
	for i in 10:
		await physics_frame
	check(p1.global_position.x > x_antes + 50.0, "saiu do canto (x %.0f -> %.0f)" % [x_antes, p1.global_position.x])
	inp1.override_active = false
	inp1.override_direction = Vector2.ZERO

	# --- Vale pros dois personagens: Zoner (P2) tambem tem air dash ---
	var buf2 = p2.get_component("InputBufferComponent")
	var inp2 = p2.get_component("InputComponent")
	p2.global_position = Vector2(960, 500)
	p2.velocity = Vector2.ZERO
	p2.air_dash_used = false
	for i in 3:
		await physics_frame
	inp2.override_active = true
	inp2.override_direction = Vector2(-1, 0)
	buf2.history._buffer.clear()
	buf2.history._add_to_buffer("punch_light")
	buf2.history._add_to_buffer("kick_light")
	var r_zoner_air = buf2.check_special_moves(air_tags)
	check(r_zoner_air.get("query", {}).get("type", "") == "air_dash", "zoner tambem tem air dash")
	inp2.override_active = false
	inp2.override_direction = Vector2.ZERO

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE WALL AIRDASH OK" if falhas == 0 else "TESTE WALL AIRDASH FALHOU")
	quit(1 if falhas else 0)
