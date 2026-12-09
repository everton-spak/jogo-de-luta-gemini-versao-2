extends SceneTree
# Comandos: LP+LK=dash, LK+HP=throw normal, tech LK+HP, charge HK+HP, dodge LP+HK.
var falhas := 0
var total := 0
func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await physics_frame
	var p1 = cena.get_node("Player1")
	var buf = p1.get_component("InputBufferComponent")
	var tags: Array[String] = ["Grounded", "Neutral"]

	# LP+LK -> dash (nao dodge)
	buf.history._add_to_buffer("punch_light")
	buf.history._add_to_buffer("kick_light")
	var r1 = buf.check_special_moves(tags)
	check(r1.get("query", {}).get("type", "") == "movement" and r1["query"].has("dash_dir"), "LP+LK gera dash")

	# LK+HP -> throw
	buf.history._add_to_buffer("kick_light")
	buf.history._add_to_buffer("punch_heavy")
	var r2 = buf.check_special_moves(tags)
	check(r2.get("query", {}).get("type", "") == "throw", "LK+HP gera throw")

	# Estado do throw normal com dados do .tres
	var st = p1.find_child("NormalThrowState", true, false)
	check(st != null and st.type_dim == "throw", "NormalThrowState existe")
	check(st != null and st.move_data != null and st.damage == 120, "dano do normal_throw.tres aplicado")
	if st:
		var atk = p1.get_component("AttackComponent")
		atk.setup_hitbox(st)
		var hb = p1.get_component("HitboxComponent")
		check(hb.is_throw and hb.damage == 120, "hitbox do throw normal ligada com dano")

	# Tech agora e LK+HP
	var p2 = cena.get_node("Opponent")
	var buf2 = p2.get_component("InputBufferComponent")
	var th = p2.get_component("ThrowHurtboxComponent")
	buf2.history._add_to_buffer("kick_light")
	buf2.history._add_to_buffer("punch_heavy")
	check(th._detect_throw_tech(), "tech detecta LK+HP")

	# Charge HK+HP simultaneos -> meter_charge
	buf.history._add_to_buffer("kick_heavy")
	buf.history._add_to_buffer("punch_heavy")
	var r3 = buf.check_special_moves(tags)
	check(r3.get("query", {}).get("type", "") == "meter_charge", "HK+HP gera meter_charge")
	buf.history._add_to_buffer("punch_light")
	buf.history._add_to_buffer("kick_heavy")
	var r4 = buf.check_special_moves(tags)
	check(r4.get("query", {}).get("type", "") == "dodge", "LP+HK gera dodge")
	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE COMANDOS OK" if falhas == 0 else "TESTE COMANDOS FALHOU")
	quit(1 if falhas else 0)
