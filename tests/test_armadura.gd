extends SceneTree
# Janela de armadura declarativa por golpe (ideia do
# Tekken 8, Power Crush, aprovada em 2026-12-30):
# armor_start_frame/armor_end_frame/armor_max_hits/
# armor_damage_multiplier/armor_vs/
# armor_absorb_delay_frames no .tres, padrao desligado
# nos 64 golpes reais. Dentro da janela e do tipo
# declarado (vazio = high,mid), absorve ate max_hits
# tomando o dano sem hitstun nem interrupcao; baixo
# fora dos tipos e throw vencem; block nao consome;
# trade absorve dos dois; projetil conta pelo nivel;
# KO vence sem consumir; atraso congela o relogio do
# golpe; hits restantes em snapshot/hash/rollback;
# validador e F11.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_armadura.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_armor.gd")

var falhas := 0
var total := 0
var sim
var mm
var p1
var p2

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _has(items: Array, fragment: String) -> bool:
	for item in items:
		if String(item).contains(fragment):
			return true
	return false

func override_dir(fighter, dir: Vector2) -> void:
	var inp = fighter.get_component("InputComponent")
	inp.override_active = true
	inp.override_direction = dir
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list = []
	inp.override_just_released_list = []

func passo(dir1: Vector2 = Vector2.ZERO,
		dir2: Vector2 = Vector2.ZERO) -> void:
	override_dir(p1, dir1)
	override_dir(p2, dir2)
	await physics_frame
	SimClock.advance(1.0 / 60.0)

func folha(fighter) -> String:
	var leaf = fighter.root_fsm.get_active_leaf()
	return String(leaf.name) if leaf else "?"

func estado(fighter, nome: String):
	var pilha: Array = [fighter]
	while not pilha.is_empty():
		var node: Node = pilha.pop_back()
		if String(node.name) == nome and node is State:
			return node
		for filho in node.get_children():
			pilha.append(filho)
	return null

func limpa_hitstop() -> void:
	for f in [p1, p2]:
		var hs = f.get_component("HitstopComponent")
		if hs:
			hs.time_left = 0.0

func prepara(pos1: Vector2, pos2: Vector2) -> void:
	p1.set_sim_position(pos1)
	p2.set_sim_position(pos2)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.reset_armor()
	p2.reset_armor()
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	p1.get_component("HealthComponent").heal(10000)
	p2.get_component("HealthComponent").heal(10000)
	p1.get_component("ScalingComboComponent").reset_combo()
	p2.get_component("ScalingComboComponent").reset_combo()
	for f in [p1, p2]:
		var hb = f.get_component("HurtboxComponent")
		hb.last_armor_absorbed = false
		hb.last_armor_remaining = -1
	limpa_hitstop()

func set_armor(fighter, nome: String, inicio: int,
		fim: int, hits: int, mult: float = 1.0,
		vs: String = "", atraso: int = 0) -> void:
	var st = estado(fighter, nome)
	st.armor_start_frame = inicio
	st.armor_end_frame = fim
	st.armor_max_hits = hits
	st.armor_damage_multiplier = mult
	st.armor_vs = vs
	st.armor_absorb_delay_frames = atraso

func limpa_armor(fighter, nome: String) -> void:
	set_armor(fighter, nome, 0, 0, 0, 1.0, "", 0)

func hp(fighter) -> int:
	return int(fighter.get_component(
		"HealthComponent").current_health)

func espera_idle(fighter, maximo: int = 300) -> void:
	for i in maximo:
		if folha(fighter) == "IdleState":
			return
		await passo()

func _init() -> void:
	# --- Dados reais: tudo desligado, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de armadura do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["ativos"]) == 0,
		"64 golpes, nenhuma armadura ativa")
	var dir := DirAccess.open("res://data/moves")
	var todos_neutros := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if int(md.armor_start_frame) != 0 \
					or int(md.armor_end_frame) != 0 \
					or int(md.armor_max_hits) != 0 \
					or float(md.armor_damage_multiplier) != 1.0 \
					or String(md.armor_vs) != "" \
					or int(md.armor_absorb_delay_frames) != 0:
				todos_neutros = false
	check(todos_neutros,
		"todo golpe real declara armadura desligada")

	# --- Validador pega erros plantados ---
	var ok_moves := [
		{"name": "a.tres", "start": 5, "end": 20,
			"max_hits": 1, "multiplier": 1.0,
			"vs": "", "delay": 0},
		{"name": "b.tres", "start": 0, "end": 0,
			"max_hits": 0, "multiplier": 1.0,
			"vs": "", "delay": 0},
	]
	check(Validator.validate_data(ok_moves)["errors"].is_empty(),
		"validador: sintetico valido passa")
	var ruim: Array = ok_moves.duplicate(true)
	ruim[0]["start"] = 21
	check(_has(Validator.validate_data(ruim)["errors"],
		"invertida"),
		"validador: janela invertida e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["vs"] = "high,throw"
	check(_has(Validator.validate_data(ruim)["errors"],
		"desconhecido"),
		"validador: tipo desconhecido em armor_vs e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["vs"] = "mid,mid"
	check(_has(Validator.validate_data(ruim)["errors"],
		"repetido"),
		"validador: tipo repetido em armor_vs e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["multiplier"] = 2.5
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"),
		"validador: multiplicador acima de 2.0 e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["max_hits"] = 101
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"),
		"validador: max_hits acima de 100 e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["delay"] = -1
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"),
		"validador: atraso negativo e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["max_hits"] = 0
	check(_has(Validator.validate_data(ruim)["warnings"],
		"nunca absorve"),
		"validador: janela com max_hits 0 e aviso")

	# --- Cena: espelho Balanced ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await physics_frame
	await physics_frame
	await physics_frame
	sim = BalanceSim.new()
	root.add_child(sim)
	sim.setup(cena)
	await sim.wait_frames(3)
	mm = sim.mm
	p1 = sim.p1
	p2 = sim.p2
	if not mm.training_mode:
		mm.set_training_mode(true)
	sim._apply_characters(0, 0)
	mm.dummy_mode = 0
	mm.ai_enabled = false
	SimClock.enable_virtual(0)
	for i in 3:
		await passo()

	# Candidato puro: janela, tipo, block, hits.
	set_armor(p2, "StandHeavyPunch", 0, 100, 2, 0.5, "")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	await passo()
	var decl: Dictionary = p2.current_armor_declaration()
	check(int(decl["max_hits"]) == 2
		and int(decl["remaining"]) == 2
		and p2.armor_candidate(decl, "mid", false)
		and p2.armor_candidate(decl, "high", false),
		"candidato: mid/high absorvem no padrao high,mid")
	check(not p2.armor_candidate(decl, "low", false),
		"candidato: baixo vence o padrao high,mid")
	check(not p2.armor_candidate(decl, "mid", true),
		"candidato: block nao consome armadura")
	var fora := decl.duplicate()
	fora["elapsed"] = 101
	check(not p2.armor_candidate(fora, "mid", false),
		"candidato: fora da janela nao absorve")
	check(p2.consume_armor(decl) == 1
		and p2.armor_hits_remaining == 1,
		"consumo: primeiro hit deixa 1 restante")
	decl = p2.current_armor_declaration()
	check(int(decl["remaining"]) == 1
		and p2.consume_armor(decl) == 0
		and p2.consume_armor(decl) == -1,
		"consumo: esgotou max_hits, nao absorve mais")
	limpa_armor(p2, "StandHeavyPunch")

	# Integrado: LP do p1 acerta p2 no golpe com
	# armadura; p2 toma dano x0.5, nao entra em hurt e
	# o golpe dele continua.
	set_armor(p2, "StandHeavyPunch", 0, 100, 1, 0.5, "")
	prepara(Vector2(600, 920), Vector2(740, 920))
	var hp2_antes := hp(p2)
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	var absorveu := false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_armor_absorbed:
			absorveu = true
			break
	check(absorveu
		and folha(p2) == "StandHeavyPunch",
		"integrado: absorveu e o golpe do defensor continua (%s)"
		% folha(p2))
	# LP dano 45, counter nao (mirror), x0.5 = 23.
	check(hp2_antes - hp(p2) == 23,
		"integrado: dano absorvido x0.5 (45 -> %d)"
		% (hp2_antes - hp(p2)))
	check(p2.armor_hits_remaining == 0,
		"integrado: consumiu o hit de armadura")
	limpa_armor(p2, "StandHeavyPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# Baixo vence: crouch LK (low) interrompe.
	set_armor(p2, "StandHeavyPunch", 0, 100, 1, 1.0, "")
	prepara(Vector2(600, 920), Vector2(740, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("CrouchLightKick", {})
	var interrompeu := false
	for i in 60:
		await passo()
		if folha(p2) != "StandHeavyPunch":
			interrompeu = true
			break
	check(interrompeu
		and not p2.get_component("HurtboxComponent") \
			.last_armor_absorbed,
		"baixo interrompe: armadura padrao nao absorve low (%s)"
		% folha(p2))
	limpa_armor(p2, "StandHeavyPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# Throw vence: grab conecta no golpe com armadura.
	set_armor(p2, "StandHeavyPunch", 0, 100, 1, 1.0, "")
	prepara(Vector2(600, 920), Vector2(700, 920))
	p1.root_fsm.change_state("NormalThrowState", {})
	var agarrou := false
	for i in 90:
		if i == 2:
			p2.root_fsm.change_state("StandHeavyPunch", {})
		await passo()
		if folha(p2) in ["ThrownState", "ThrowTechState"] \
				or "Thrown" in p2.root_fsm.get_tags():
			agarrou = true
			break
	check(agarrou,
		"throw vence a armadura e agarra (%s)" % folha(p2))
	limpa_armor(p2, "StandHeavyPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# KO vence sem consumir: dano letal nao absorve.
	set_armor(p2, "StandHeavyPunch", 0, 100, 1, 1.0, "")
	prepara(Vector2(600, 920), Vector2(740, 920))
	p2.get_component("HealthComponent").current_health = 10
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 60:
		await passo()
		if hp(p2) <= 0:
			break
	check(hp(p2) <= 0
		and not p2.get_component("HurtboxComponent") \
			.last_armor_absorbed,
		"KO vence: dano letal nao e absorvido")
	limpa_armor(p2, "StandHeavyPunch")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	await espera_idle(p1)
	await espera_idle(p2)

	# Trade: os dois com armadura absorvem e continuam.
	set_armor(p1, "StandLightPunch", 0, 100, 1, 1.0, "")
	set_armor(p2, "StandLightPunch", 0, 100, 1, 1.0, "")
	prepara(Vector2(600, 920), Vector2(740, 920))
	var hp1_antes := hp(p1)
	hp2_antes = hp(p2)
	p1.root_fsm.change_state("StandLightPunch", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	for i in 60:
		await passo()
		if p1.get_component("HurtboxComponent") \
				.last_armor_absorbed \
				and p2.get_component("HurtboxComponent") \
				.last_armor_absorbed:
			break
	check(p1.get_component("HurtboxComponent") \
			.last_armor_absorbed
		and p2.get_component("HurtboxComponent") \
			.last_armor_absorbed
		and hp(p1) < hp1_antes and hp(p2) < hp2_antes,
		"trade: os dois absorvem e tomam dano (%s/%s)"
		% [folha(p1), folha(p2)])
	limpa_armor(p1, "StandLightPunch")
	limpa_armor(p2, "StandLightPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# Projetil conta pelo nivel: hadouken (mid) absorvido.
	set_armor(p2, "StandHeavyPunch", 0, 300, 1, 1.0, "")
	prepara(Vector2(400, 920), Vector2(800, 920))
	p1.root_fsm.change_state("StandHadoukenLight", {})
	var proj_absorveu := false
	for i in 240:
		if i == 5:
			p2.root_fsm.change_state("StandHeavyPunch", {})
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_armor_absorbed:
			proj_absorveu = true
			break
		if folha(p2) not in ["IdleState", "StandHeavyPunch"]:
			break
	check(proj_absorveu,
		"projetil mid e absorvido na janela (%s)"
		% folha(p2))
	limpa_armor(p2, "StandHeavyPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# Atraso de absorcao congela o relogio do golpe.
	set_armor(p2, "StandHeavyPunch", 0, 100, 1, 1.0, "", 10)
	prepara(Vector2(600, 920), Vector2(740, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	absorveu = false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_armor_absorbed:
			absorveu = true
			break
	limpa_hitstop()
	var clock_antes := int(p2.get_component(
		"AttackComponent").clock_elapsed())
	for i in 5:
		await passo()
		limpa_hitstop()
	var clock_depois := int(p2.get_component(
		"AttackComponent").clock_elapsed())
	check(absorveu and clock_depois == clock_antes,
		"atraso congela o relogio do golpe (%d -> %d)"
		% [clock_antes, clock_depois])
	limpa_armor(p2, "StandHeavyPunch")
	await espera_idle(p1)
	await espera_idle(p2)

	# Reset de round limpa hits/atraso.
	p2.armor_hits_remaining = 1
	p2.armor_move_key = "StandHeavyPunch#1"
	p2.armor_delay_frames_left = 5
	mm.reset_positions()
	check(p2.armor_hits_remaining == 0
		and p2.armor_move_key == ""
		and p2.armor_delay_frames_left == 0,
		"reset de round limpa a armadura")

	# Painel F11: declaracao do golpe e defensor.
	mm.set_frame_data_enabled(true)
	set_armor(p1, "StandLightPunch", 2, 20, 1, 0.5,
		"high,mid", 5)
	set_armor(p2, "StandHeavyPunch", 0, 100, 2, 1.0, "")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 3:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(int(snap["armor_start"]) == 2
		and int(snap["armor_end"]) == 20
		and int(snap["armor_max_hits"]) == 1
		and float(snap["armor_multiplier"]) == 0.5
		and String(snap["armor_defender"]) \
			.contains("hits 2/2"),
		"F11: armadura do golpe e do defensor no snapshot")
	check("armadura janela 2-20f vs high,mid hits 1 dano x0.50 atraso 5f"
		in mm.frame_data_text(),
		"F11: texto mostra a armadura")
	limpa_armor(p1, "StandLightPunch")
	limpa_armor(p2, "StandHeavyPunch")
	mm.set_frame_data_enabled(false)
	await espera_idle(p1)
	await espera_idle(p2)

	# Snapshot/rollback: hits restantes/atraso restauram
	# e a re-simulacao converge.
	set_armor(p2, "StandHeavyPunch", 0, 100, 2, 1.0, "", 3)
	prepara(Vector2(600, 920), Vector2(740, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	absorveu = false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_armor_absorbed:
			absorveu = true
			break
	check(absorveu and p2.armor_hits_remaining == 1,
		"snapshot: absorveu antes da foto, resta 1 hit")
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 40:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot da armadura restaurado")
	check(p2.armor_hits_remaining == 1
		and p2.armor_move_key != "",
		"restore volta hits restantes (%s)"
		% p2.armor_hash_part())
	var hashes2: Array = []
	for i in 40:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")
	limpa_armor(p2, "StandHeavyPunch")

	SimClock.disable_virtual()
	print("ARMADURA: %d checagens, %d falhas"
		% [total, falhas])
	quit(1 if falhas > 0 else 0)
