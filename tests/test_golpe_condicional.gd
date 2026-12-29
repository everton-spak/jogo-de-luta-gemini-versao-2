extends SceneTree
# Golpe condicional declarativo de uso limitado (ideia do
# Mortal Kombat 11, Krushing Blow, aprovada em
# 2026-12-28): conditional_trigger/
# conditional_uses_per_match/conditional_damage_multiplier/
# conditional_launch no .tres, padrao desligado nos 64
# golpes reais; sintetico dispara no contato limpo com
# gatilho counter/punish/whiffs_seguidos, consome 1 uso da
# partida (persiste entre rounds, zera em partida nova),
# block/whiff/trade nao disparam, launch vira juggle,
# validador de gatilho/faixa, leitura no F11 e
# snapshot/rollback.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_golpe_condicional.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_conditional.gd")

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

func passo(dir2: Vector2 = Vector2.ZERO) -> void:
	override_dir(p1, Vector2.ZERO)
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
	p1.conditional_tracking.clear()
	p2.conditional_tracking.clear()
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	p2.get_component("HealthComponent").heal(10000)
	p2.get_component("ScalingComboComponent").reset_combo()
	p2.get_component("HurtboxComponent").last_conditional_fired = false
	limpa_hitstop()

func set_cond(fighter, nome: String, trigger: String,
		uses: int, mult: float, launch: bool) -> void:
	var st = estado(fighter, nome)
	st.conditional_trigger = trigger
	st.conditional_uses_per_match = uses
	st.conditional_damage_multiplier = mult
	st.conditional_launch = launch

func limpa_cond(fighter, nome: String) -> void:
	set_cond(fighter, nome, "", 0, 1.0, false)

func hp2() -> int:
	return int(p2.get_component("HealthComponent").current_health)

func espera_idle(fighter, maximo: int = 240) -> void:
	for i in maximo:
		if folha(fighter) == "IdleState":
			return
		await passo()

func _init() -> void:
	# --- Dados reais: tudo desligado, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador condicional do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["ativos"]) == 0,
		"64 golpes, nenhum condicional ativo")
	var dir := DirAccess.open("res://data/moves")
	var todos_neutros := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if String(md.conditional_trigger) != "" \
					or int(md.conditional_uses_per_match) != 0 \
					or float(md.conditional_damage_multiplier) != 1.0 \
					or bool(md.conditional_launch):
				todos_neutros = false
	check(todos_neutros,
		"todo golpe real declara condicional desligado")

	# --- Validador pega erros plantados ---
	var ok := [
		{"name": "a.tres", "trigger": "counter", "uses": 1,
			"multiplier": 2.0, "launch": true},
		{"name": "b.tres", "trigger": "", "uses": 0,
			"multiplier": 1.0, "launch": false},
	]
	check(Validator.validate_data(ok)["errors"].is_empty(),
		"validador: sintetico valido passa")
	var ruim: Array = ok.duplicate(true)
	ruim[0]["trigger"] = "combo_longo"
	check(_has(Validator.validate_data(ruim)["errors"],
		"conditional_trigger"),
		"validador: gatilho desconhecido e erro")
	ruim = ok.duplicate(true)
	ruim[0]["uses"] = 11
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: usos acima de 10 e erro")
	ruim = ok.duplicate(true)
	ruim[0]["uses"] = -1
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: usos negativo e erro")
	ruim = ok.duplicate(true)
	ruim[0]["multiplier"] = 0.5
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: mult abaixo de 1.0 e erro")
	ruim = ok.duplicate(true)
	ruim[0]["multiplier"] = 3.5
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: mult acima de 3.0 e erro")
	ruim = ok.duplicate(true)
	ruim[0]["launch"] = "sim"
	check(_has(Validator.validate_data(ruim)["errors"],
		"conditional_launch"),
		"validador: launch nao booleano e erro")
	ruim = ok.duplicate(true)
	ruim[0]["uses"] = 0
	check(_has(Validator.validate_data(ruim)["warnings"],
		"nunca dispara"),
		"validador: gatilho com usos 0 e aviso")
	ruim = ok.duplicate(true)
	ruim[0]["multiplier"] = 1.0
	ruim[0]["launch"] = false
	check(_has(Validator.validate_data(ruim)["warnings"],
		"efeito e neutro"),
		"validador: disparo com efeito neutro e aviso")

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

	# Contextos puros: block/trade nao disparam nem consomem;
	# counter x punish se distinguem pela recovery.
	p1.reset_conditional_match()
	var ctx := {"is_blocking": true, "trade": false,
		"defender_attacking": true, "defender_in_recovery": false}
	var r: Dictionary = p1.resolve_conditional_hit(
		"StandLightPunch", "counter", 1, 2.0, true, ctx)
	check(not bool(r["fired"]) and int(r["uses_left"]) == 1,
		"block nao dispara nem consome")
	ctx["is_blocking"] = false
	ctx["trade"] = true
	r = p1.resolve_conditional_hit(
		"StandLightPunch", "counter", 1, 2.0, true, ctx)
	check(not bool(r["fired"]) and int(r["uses_left"]) == 1,
		"trade nao dispara nem consome")
	ctx["trade"] = false
	ctx["defender_in_recovery"] = true
	r = p1.resolve_conditional_hit(
		"StandLightPunch", "counter", 1, 2.0, true, ctx)
	check(not bool(r["fired"]),
		"counter nao dispara na recovery (isso e punish)")
	r = p1.resolve_conditional_hit(
		"StandLightPunch", "punish", 1, 2.0, false, ctx)
	check(bool(r["fired"]) and int(r["uses_left"]) == 0,
		"punish dispara na recovery e consome o uso")
	r = p1.resolve_conditional_hit(
		"StandLightPunch", "punish", 1, 2.0, false, ctx)
	check(not bool(r["fired"]),
		"uso esgotado nao dispara de novo")
	p1.reset_conditional_match()

	# Counter integrado: p2 atacando, LP do p1 conecta,
	# dano dobra (45 -> 90) e launch joga pra juggle.
	set_cond(p1, "StandLightPunch", "counter", 1, 2.0, true)
	prepara(Vector2(600, 920), Vector2(740, 920))
	var hp_antes := hp2()
	p2.root_fsm.change_state("StandHadoukenLight", {})
	p1.root_fsm.change_state("StandLightPunch", {})
	var disparou := false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_conditional_fired:
			disparou = true
			break
	check(disparou, "counter integrado dispara no contato limpo")
	check(hp_antes - hp2() == 90,
		"counter integrado dobra o dano (45 -> %d)"
		% (hp_antes - hp2()))
	check(p1.conditional_uses_left("StandLightPunch", 1) == 0,
		"counter integrado consome o uso da partida")
	var tags2: Array = p2.root_fsm.get_tags()
	check("Juggling" in tags2 or p2.velocity.y < 0.0,
		"launch joga o defensor pra juggle (folha %s)"
		% folha(p2))

	# Uso persiste entre rounds; sequencia de whiffs nao.
	mm.reset_positions()
	check(p1.conditional_uses_left("StandLightPunch", 1) == 0,
		"uso consumido persiste no reset de round")
	limpa_cond(p1, "StandLightPunch")

	# Punish integrado: p2 erra o pesado, p1 acerta na
	# recovery dele.
	p1.reset_conditional_match()
	set_cond(p1, "StandLightPunch", "punish", 1, 2.0, false)
	prepara(Vector2(600, 920), Vector2(760, 920))
	p2.root_fsm.change_state("StandHeavyPunch", {})
	var atk2 = p2.get_component("AttackComponent")
	for i in 120:
		await passo()
		if String(atk2.current_phase()) == "recovery":
			break
	hp_antes = hp2()
	p1.root_fsm.change_state("StandLightPunch", {})
	disparou = false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_conditional_fired:
			disparou = true
			break
	check(disparou and hp_antes - hp2() == 90,
		"punish integrado dispara na recovery (dano %d)"
		% (hp_antes - hp2()))
	limpa_cond(p1, "StandLightPunch")

	# Whiffs seguidos: 3 whiffs contam, contato antes nao
	# dispara, o 4o golpe acertando dispara e reseta.
	p1.reset_conditional_match()
	set_cond(p1, "StandLightPunch", "whiffs_seguidos",
		1, 2.0, false)
	for w in 3:
		prepara(Vector2(600, 920), Vector2(1700, 920))
		p1.root_fsm.change_state("StandLightPunch", {})
		await espera_idle(p1)
		for i in 3:
			await passo()
	check(p1.conditional_whiffs("StandLightPunch") == 3,
		"3 whiffs seguidos contam na sequencia (%d)"
		% p1.conditional_whiffs("StandLightPunch"))
	check(p1.conditional_uses_left("StandLightPunch", 1) == 1,
		"whiff nao consome uso")
	prepara(Vector2(600, 920), Vector2(740, 920))
	hp_antes = hp2()
	p1.root_fsm.change_state("StandLightPunch", {})
	disparou = false
	for i in 60:
		await passo()
		if p2.get_component("HurtboxComponent") \
				.last_conditional_fired:
			disparou = true
			break
	check(disparou and hp_antes - hp2() == 90,
		"whiffs_seguidos dispara no acerto apos 3 whiffs")
	await espera_idle(p1)
	for i in 3:
		await passo()
	check(p1.conditional_whiffs("StandLightPunch") == 0,
		"contato reseta a sequencia de whiffs")
	limpa_cond(p1, "StandLightPunch")

	# Block integrado com sequencia cheia nao dispara.
	p1.reset_conditional_match()
	set_cond(p1, "StandLightPunch", "whiffs_seguidos",
		1, 2.0, false)
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.conditional_whiff_streak["StandLightPunch"] = 3
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 40:
		await passo(Vector2(1, 0))
	await espera_idle(p1)
	for i in 3:
		await passo()
	check(not p2.get_component("HurtboxComponent") \
			.last_conditional_fired
		and p1.conditional_uses_left("StandLightPunch", 1) == 1,
		"block com sequencia cheia nao dispara nem consome")
	limpa_cond(p1, "StandLightPunch")

	# Painel F11: gatilho/usos restantes/efeito/whiffs.
	mm.set_frame_data_enabled(true)
	set_cond(p1, "StandLightPunch", "counter", 2, 1.5, true)
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 3:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(String(snap["conditional_trigger"]) == "counter"
		and int(snap["conditional_uses"]) == 2
		and int(snap["conditional_uses_left"]) == 2
		and float(snap["conditional_multiplier"]) == 1.5
		and bool(snap["conditional_launch"]),
		"F11: gatilho/usos/efeito no snapshot")
	check("condicional gatilho counter usos 2/2 dano x1.50 launch sim whiffs 0"
		in mm.frame_data_text(),
		"F11: texto mostra o condicional")
	limpa_cond(p1, "StandLightPunch")
	mm.set_frame_data_enabled(false)

	# Snapshot/rollback: uso consumido e sequencia
	# restauram e a re-simulacao converge.
	p1.reset_conditional_match()
	set_cond(p1, "StandLightPunch", "whiffs_seguidos",
		1, 2.0, false)
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.conditional_uses_consumed["StandLightPunch"] = 1
	p1.conditional_whiff_streak["StandLightPunch"] = 2
	p1.root_fsm.change_state("StandLightPunch", {})
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 20:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot do condicional restaurado")
	check(p1.conditional_uses_left("StandLightPunch", 1) == 0
		and p1.conditional_whiffs("StandLightPunch") == 2,
		"restore volta uso consumido e sequencia")
	var hashes2: Array = []
	for i in 20:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")
	limpa_cond(p1, "StandLightPunch")

	# Partida nova zera os usos.
	mm.start_new_match()
	check(p1.conditional_uses_left("StandLightPunch", 1) == 1
		and p1.conditional_uses_consumed.is_empty(),
		"partida nova zera os usos do condicional")

	SimClock.disable_virtual()
	print("GOLPE CONDICIONAL: %d checagens, %d falhas"
		% [total, falhas])
	quit(1 if falhas > 0 else 0)
