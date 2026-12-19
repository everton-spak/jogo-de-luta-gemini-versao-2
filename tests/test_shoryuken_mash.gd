extends SceneTree
# Regressao (2026-12-19): mash do mesmo botao de soco apos o shoryuken
# reativava a fase de carga — no chao congelava o deslize agachado
# (LP 195px -> 42px) e no ar matava a subida (FallState). Desenho
# aprovado pelo Everton: reaperto rearma SO o brilho visual da carga,
# sem congelar, sem afundar e sem mudar dano. Segurar na carga
# inicial continua valendo.
# godot --headless --path . --script res://tests/test_shoryuken_mash.gd

var falhas := 0
var total := 0
var p1
var inp
var special
var viu_brilho := false

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func esperar(frames: int) -> void:
	for i in frames:
		await physics_frame

func preparar() -> void:
	inp.override_active = true
	inp.override_held_list = []
	inp.override_just_pressed_list = []
	p1.velocity = Vector2.ZERO
	p1.global_position = Vector2(600, 920)
	p1.root_fsm.change_state("IdleState", {})
	await esperar(4)
	p1.velocity = Vector2.ZERO
	p1.global_position = Vector2(600, 920)

# Executa o shoryuken segurando o botao por hold_frames, soltando e,
# se mash, apertando/soltando 3/3 frames ate o fim. Retorna altura do pico.
func shoryuken(estado: String, btn: String, hold_frames: int, mash: bool) -> float:
	await preparar()
	inp.override_held_list = [btn]
	p1.root_fsm.change_state(estado, {})
	var min_y := 920.0
	for f in 140:
		if f == hold_frames:
			inp.override_held_list = []
		elif mash and f > hold_frames:
			inp.override_held_list = [btn] if ((f - hold_frames) / 3) % 2 == 0 else []
		await physics_frame
		min_y = min(min_y, p1.global_position.y)
		if p1.modulate != Color.WHITE:
			viu_brilho = true
	inp.override_held_list = []
	return 920.0 - min_y

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await esperar(12)
	p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	p2.global_position = Vector2(1600, 920)
	var mm = cena.get_node("MatchManager")
	mm.set_training_mode(true)
	await esperar(3)
	p1.apply_character(load("res://data/characters/balanced.tres"))
	inp = p1.get_component("InputComponent")
	special = p1.get_component("SpecialMechanicComponent")

	var lp_normal := await shoryuken("ShoryukenLight", "punch_light", 2, false)
	print("LP normal pico: ", lp_normal)
	check(lp_normal > 150.0, "shoryuken LP normal sobe (>150px)")

	viu_brilho = false
	var lp_mash := await shoryuken("ShoryukenLight", "punch_light", 2, true)
	print("LP mash pico: ", lp_mash, " brilhos: ", special.repress_pulse_count)
	check(lp_mash > 150.0, "mash LP nao trava o shoryuken no chao (>150px)")
	check(special.repress_pulse_count >= 3, "reaperto rearma o brilho varias vezes (LP)")
	check(viu_brilho, "brilho do reaperto aparece no sprite (modulate)")
	check(special.charge_multiplier == 1.0, "reaperto nao muda o multiplier de dano")
	check(int(load("res://data/moves/shoryuken_light.tres").damage) == 105, "dano LP continua 105")

	var hp_mash := await shoryuken("ShoryukenHeavy", "punch_heavy", 2, true)
	print("HP mash pico: ", hp_mash, " brilhos: ", special.repress_pulse_count)
	check(hp_mash > 240.0, "mash HP nao trava o shoryuken no chao (>240px)")
	check(special.repress_pulse_count >= 3, "reaperto rearma o brilho varias vezes (HP)")
	check(int(load("res://data/moves/shoryuken_heavy.tres").damage) == 140, "dano HP continua 140")

	# Reaperto no ar nao mata a subida.
	await preparar()
	inp.override_held_list = ["punch_light"]
	p1.root_fsm.change_state("ShoryukenLight", {})
	await esperar(2)
	inp.override_held_list = []
	var subiu := false
	for f in 60:
		await physics_frame
		if p1.global_position.y < 850.0:
			subiu = true
			break
	check(subiu, "shoryuken LP saiu do chao para o teste no ar")
	inp.override_held_list = ["punch_light"]
	await esperar(3)
	check(p1.velocity.y < 0.0, "reaperto no ar nao zera a subida (vy<0)")
	check(not str(p1.root_fsm.current_state.name).contains("Fall"), "reaperto no ar nao cai para FallState")
	check(special.repress_pulse_count >= 1, "reaperto no ar tambem da brilho")
	inp.override_held_list = []
	await esperar(90)

	# Carga intencional: segurar mantem no chao; soltar lanca normal.
	await preparar()
	inp.override_held_list = ["punch_light"]
	p1.root_fsm.change_state("ShoryukenLight", {})
	await esperar(30)
	check(p1.global_position.y >= 915.0, "segurar o botao mantem a carga no chao")
	inp.override_held_list = []
	var min_y := 920.0
	for f in 140:
		await physics_frame
		min_y = min(min_y, p1.global_position.y)
		if p1.modulate != Color.WHITE:
			viu_brilho = true
	print("LP apos carga pico: ", 920.0 - min_y)
	check(920.0 - min_y > 150.0, "soltar apos carga lanca o shoryuken (>150px)")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE SHORYUKEN MASH OK" if falhas == 0 else "TESTE SHORYUKEN MASH FALHOU")
	quit(1 if falhas else 0)
