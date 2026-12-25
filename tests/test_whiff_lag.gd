extends SceneTree
# Whiff-lag declarativo por golpe (ideia do Rivals of Aether,
# aprovada em 2026-12-25): whiff_recovery_multiplier no .tres,
# padrao neutro 1.0 em todos os golpes reais; sintetico 1.5
# alonga so a recovery sem contato (nem hit, nem block),
# arredondamento round(recovery*mult), validador de faixa,
# leitura no painel F11 e snapshot/rollback no meio da
# recovery alongada. Nenhum golpe real muda de numero.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_whiff_lag.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_whiff_lag.gd")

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

func override_zero(fighter) -> void:
	var inp = fighter.get_component("InputComponent")
	inp.override_active = true
	inp.override_direction = Vector2.ZERO
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list = []
	inp.override_just_released_list = []

func passo() -> void:
	override_zero(p1)
	override_zero(p2)
	await physics_frame
	SimClock.advance(1.0 / 60.0)

func folha(fighter) -> String:
	var leaf = fighter.root_fsm.get_active_leaf()
	return String(leaf.name) if leaf else "?"

func estado(fighter, nome: String):
	return fighter.root_fsm.get_active_leaf() \
		if folha(fighter) == nome else _acha_estado(fighter, nome)

func _acha_estado(fighter, nome: String):
	var pilha: Array = [fighter]
	while not pilha.is_empty():
		var node: Node = pilha.pop_back()
		if String(node.name) == nome and node is State:
			return node
		for filho in node.get_children():
			pilha.append(filho)
	return null

# Dispara o golpe e conta frames ate sair dele. contato:
# "" = whiff, "hit"/"block" = confirma contato no active.
func duracao_golpe(nome: String, mult: float,
		contato: String) -> int:
	var st = estado(p1, nome)
	st.whiff_recovery_multiplier = mult
	p1.global_position = Vector2(600, 920)
	p2.global_position = Vector2(1700, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	for i in 3:
		await passo()
	var cancel = p1.get_component("CancelComponent")
	cancel._contact_result = "whiff"
	cancel._hit_confirmed = false
	p1.root_fsm.change_state(nome, {})
	var frames := 0
	var confirmou := false
	while folha(p1) == nome and frames < 200:
		await passo()
		frames += 1
		if contato != "" and not confirmou and frames >= 6:
			cancel.confirm_hit()
			if contato == "block":
				cancel.confirm_block()
			confirmou = true
	st.whiff_recovery_multiplier = 1.0
	return frames

func _init() -> void:
	# --- Conta pura: arredondamento declarado ---
	check(AttackComponent.whiff_recovery_for(16, 1.5) == 24,
		"round(16 x 1.5) = 24")
	check(AttackComponent.whiff_recovery_for(15, 1.5) == 23,
		"round(15 x 1.5) = 23 (.5 pra cima)")
	check(AttackComponent.whiff_recovery_for(16, 1.0) == 16,
		"mult 1.0 neutro: recovery igual")
	check(AttackComponent.whiff_recovery_for(0, 1.5) == 0,
		"recovery 0 nao alonga")
	check(AttackComponent.whiff_recovery_for(10, 0.5) == 10,
		"mult abaixo de 1.0 nao encurta")

	# --- Dados reais: todos neutros, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de whiff-lag do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["com_whiff_lag"]) == 0,
		"64 .tres conferidos, nenhum com whiff-lag ativo")
	var dir := DirAccess.open("res://data/moves")
	var todos_neutros := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if float(md.whiff_recovery_multiplier) != 1.0:
				todos_neutros = false
	check(todos_neutros,
		"todo golpe real declara whiff_recovery_multiplier 1.0")

	# --- Validador pega erros plantados ---
	var valido := [{"name": "sintetico.tres", "multiplier": 1.5,
		"recovery": 16, "recovery_close": 0}]
	check(Validator.validate_data(valido)["errors"].is_empty(),
		"validador: sintetico 1.5 valido passa")
	var ruim: Array = valido.duplicate(true)
	ruim[0]["multiplier"] = 0.5
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"),
		"validador: mult 0.5 fora da faixa e erro")
	ruim = valido.duplicate(true)
	ruim[0]["multiplier"] = 2.5
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"),
		"validador: mult 2.5 fora da faixa e erro")
	ruim = valido.duplicate(true)
	ruim[0]["multiplier"] = null
	check(_has(Validator.validate_data(ruim)["errors"],
		"ausente ou nao numerico"),
		"validador: mult ausente e erro")
	ruim = valido.duplicate(true)
	ruim[0]["recovery"] = 0
	check(_has(Validator.validate_data(ruim)["warnings"],
		"sem efeito"),
		"validador: mult > 1 sem recovery e aviso")

	# --- Cena ---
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
	sim._apply_characters(0, 1)
	mm.dummy_mode = 0
	mm.ai_enabled = false
	SimClock.enable_virtual(0)
	override_zero(p1)
	override_zero(p2)

	# StandLightPunch do Balanced far: startup 3 + active 3 +
	# recovery 25 = 31f; whiff 1.5: recovery round(37.5)=38,
	# total 44f (+13).
	var base := await duracao_golpe("StandLightPunch", 1.0, "")
	var whiff := await duracao_golpe("StandLightPunch", 1.5, "")
	check(whiff == base + 13,
		"sintetico 1.5 alonga so o whiff (+13f: %d -> %d)"
		% [base, whiff])
	var hit := await duracao_golpe("StandLightPunch", 1.5, "hit")
	check(hit == base,
		"hit nao alonga (duracao normal %d)" % hit)
	var block := await duracao_golpe(
		"StandLightPunch", 1.5, "block")
	check(block == base,
		"block nao alonga (duracao normal %d)" % block)

	# Projétil: StandHadoukenLight startup 3 + active 40 +
	# recovery 16 = 59f; whiff 1.5 alonga +8f.
	var proj_base := await duracao_golpe(
		"StandHadoukenLight", 1.0, "")
	var proj_whiff := await duracao_golpe(
		"StandHadoukenLight", 1.5, "")
	check(proj_whiff == proj_base + 8,
		"projetil sintetico 1.5 alonga o whiff (+8f: %d -> %d)"
		% [proj_base, proj_whiff])

	# Contato real: p2 na frente, golpe conecta e a recovery
	# efetiva volta pra normal mesmo com mult sintetico.
	var st = estado(p1, "StandLightPunch")
	st.whiff_recovery_multiplier = 1.5
	p1.global_position = Vector2(600, 920)
	p2.global_position = Vector2(760, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	for i in 3:
		await passo()
	var cancel = p1.get_component("CancelComponent")
	cancel._contact_result = "whiff"
	cancel._hit_confirmed = false
	p1.root_fsm.change_state("StandLightPunch", {})
	var conectou := false
	for i in 40:
		await passo()
		if cancel.contact_result() in ["hit", "block"]:
			conectou = true
			break
	var atk = p1.get_component("AttackComponent")
	check(conectou and atk.contact_made()
		and atk.effective_recovery_frames()
			== atk.current_recovery_frames(),
		"contato real: recovery efetiva normal com mult 1.5")
	st.whiff_recovery_multiplier = 1.0
	for i in 60:
		await passo()
		if folha(p1) != "StandLightPunch":
			break

	# Painel F11: whiff recovery e multiplicador ao lado.
	mm.set_frame_data_enabled(true)
	st.whiff_recovery_multiplier = 1.5
	p1.global_position = Vector2(600, 920)
	p2.global_position = Vector2(1700, 920)
	p1.root_fsm.change_state("IdleState", {})
	for i in 3:
		await passo()
	cancel._contact_result = "whiff"
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 5:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(int(snap["whiff_recovery"]) == 38
		and float(snap["whiff_multiplier"]) == 1.5,
		"F11: whiff recovery 38 x1.50 no snapshot")
	check("recovery no whiff 38 (x1.50)" in mm.frame_data_text(),
		"F11: texto mostra recovery no whiff")
	st.whiff_recovery_multiplier = 1.0
	mm.set_frame_data_enabled(false)

	# Snapshot/rollback no meio da recovery alongada: passa do
	# total normal (31f) ainda em recovery, fotografa, roda,
	# restaura e re-simula convergente.
	st.whiff_recovery_multiplier = 1.5
	p1.global_position = Vector2(600, 920)
	# p2 atras: projétil do teste anterior ainda voa pra direita
	# e confirmaria contato se acertasse o p2.
	p2.global_position = Vector2(200, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	for i in 3:
		await passo()
	cancel._contact_result = "whiff"
	cancel._hit_confirmed = false
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 34:
		await passo()
	check(folha(p1) == "StandLightPunch"
		and atk.effective_recovery_frames() == 38,
		"alem do total normal, ainda em recovery alongada")
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 20:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot da recovery alongada restaurado")
	check(folha(p1) == "StandLightPunch"
		and atk.effective_recovery_frames() == 38
		and cancel.contact_result() == "whiff",
		"restore volta golpe, whiff e recovery efetiva 38")
	var hashes2: Array = []
	for i in 20:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")
	st.whiff_recovery_multiplier = 1.0

	SimClock.disable_virtual()
	print("WHIFF-LAG: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
