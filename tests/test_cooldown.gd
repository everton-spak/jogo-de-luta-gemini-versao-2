extends SceneTree
# Cooldown declarativo por golpe e grupo (ideia do Granblue
# Fantasy Versus: Rising, aprovada em 2026-12-27):
# cooldown_frames/cooldown_group/cooldown_start no .tres,
# padrao neutro 0 nos 64 golpes reais; sintetico bloqueia
# no gate e em transicao direta sem gastar medidor/carga,
# grupo compartilha o bloqueio, gatilhos uso/contato/
# fim_projetil, whiff nao dispara, expiracao libera, reset
# de round zera, validador de faixa/grupo/gatilho, leitura
# no painel F11 e snapshot/rollback.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_cooldown.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_cooldown.gd")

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
	p1.reset_cooldowns()
	p2.reset_cooldowns()
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	p2.get_component("HealthComponent").heal(10000)
	p2.get_component("ScalingComboComponent").reset_combo()
	limpa_hitstop()

func set_cd(fighter, nome: String, frames: int,
		group: String, start: String) -> void:
	var st = estado(fighter, nome)
	st.cooldown_frames = frames
	st.cooldown_group = group
	st.cooldown_start = start

func limpa_cd(fighter, nome: String) -> void:
	set_cd(fighter, nome, 0, "", "uso")

# Espera voltar pra Idle (maximo de ticks).
func espera_idle(fighter, maximo: int = 240,
		dir2: Vector2 = Vector2.ZERO) -> void:
	for i in maximo:
		if folha(fighter) == "IdleState":
			return
		await passo(dir2)

func _init() -> void:
	# --- Dados reais: tudo neutro, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de cooldown do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["com_cooldown"]) == 0
		and int(projeto["grupos"]) == 0,
		"64 golpes cooldown 0, nenhum grupo declarado")
	var dir := DirAccess.open("res://data/moves")
	var todos_neutros := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if int(md.cooldown_frames) != 0 \
					or String(md.cooldown_group) != "" \
					or String(md.cooldown_start) != "uso":
				todos_neutros = false
	check(todos_neutros,
		"todo golpe real declara cooldown 0/grupo vazio/uso")

	# --- Validador pega erros plantados ---
	var ok := [
		{"name": "a.tres", "frames": 90, "group": "blast",
			"start": "fim_projetil", "spawn_tick": 31},
		{"name": "b.tres", "frames": 0, "group": "blast",
			"start": "uso", "spawn_tick": 31},
	]
	check(Validator.validate_data(ok)["errors"].is_empty(),
		"validador: sintetico valido passa")
	var ruim: Array = ok.duplicate(true)
	ruim[0]["frames"] = -1
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: frames negativo e erro")
	ruim = ok.duplicate(true)
	ruim[0]["frames"] = 3601
	check(_has(Validator.validate_data(ruim)["errors"],
		"fora da faixa"), "validador: frames acima de 3600 e erro")
	ruim = ok.duplicate(true)
	ruim[0]["frames"] = null
	check(_has(Validator.validate_data(ruim)["errors"],
		"ausente ou nao numerico"),
		"validador: frames ausente e erro")
	ruim = ok.duplicate(true)
	ruim[0]["start"] = "depois"
	check(_has(Validator.validate_data(ruim)["errors"],
		"cooldown_start"), "validador: gatilho invalido e erro")
	ruim = ok.duplicate(true)
	ruim[0]["group"] = "grupo com espaco"
	check(_has(Validator.validate_data(ruim)["errors"],
		"cooldown_group"), "validador: grupo com espaco e erro")
	ruim = ok.duplicate(true)
	ruim[0]["spawn_tick"] = 0
	check(_has(Validator.validate_data(ruim)["warnings"],
		"nunca dispara"),
		"validador: fim_projetil sem projetil e aviso")
	ruim = [ok[0].duplicate()]
	check(_has(Validator.validate_data(ruim)["warnings"],
		"um membro so"), "validador: grupo de um membro e aviso")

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

	var lp = estado(p1, "StandLightPunch")
	var hpunch = estado(p1, "StandHeavyPunch")
	var had = estado(p1, "StandHadoukenLight")

	# Uso: timer arma ao entrar, recusa direta e no gate,
	# expiracao libera.
	set_cd(p1, "StandLightPunch", 90, "", "uso")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	check(p1.cooldown_remaining_for_state(lp) == 90
		and not p1.cooldown_allows_state(lp),
		"uso: timer arma ao entrar no golpe (90)")
	await espera_idle(p1)
	var restante: int = p1.cooldown_remaining_for_state(lp)
	check(restante > 0, "uso: timer segue apos o golpe (%d)"
		% restante)
	p1.root_fsm.change_state("StandLightPunch", {})
	check(folha(p1) == "IdleState",
		"uso: transicao direta recusada em cooldown")
	check(not p1.root_fsm.passes_cancel_gate(
		{"type": "punch", "strength": "light",
		"stance": "ground"}),
		"uso: gate de cancel recusa em cooldown")
	for i in restante + 2:
		await passo()
	check(p1.cooldown_allows_state(lp),
		"uso: expiracao libera o golpe")
	p1.root_fsm.change_state("StandLightPunch", {})
	check(folha(p1) == "StandLightPunch",
		"uso: golpe entra de novo apos expirar")
	await espera_idle(p1)
	limpa_cd(p1, "StandLightPunch")

	# Grupo: versoes compartilham o bloqueio, inclusive
	# membro com frames 0; cooldown vale o do golpe usado.
	set_cd(p1, "StandLightPunch", 120, "soco", "uso")
	set_cd(p1, "StandHeavyPunch", 0, "soco", "uso")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	check(not p1.cooldown_allows_state(hpunch),
		"grupo: outra versao bloqueia junto")
	await espera_idle(p1)
	p1.root_fsm.change_state("StandHeavyPunch", {})
	check(folha(p1) == "IdleState",
		"grupo: versao frames 0 recusada pelo grupo")
	limpa_cd(p1, "StandLightPunch")
	limpa_cd(p1, "StandHeavyPunch")

	# Contato whiff: pendencia limpa sem cooldown.
	set_cd(p1, "StandLightPunch", 60, "", "contato")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	check(p1.cooldown_is_pending_for_state(lp)
		and p1.cooldown_remaining_for_state(lp) == 0,
		"contato: pendente ate conectar, sem timer")
	await espera_idle(p1)
	for i in 3:
		await passo()
	check(not p1.cooldown_is_pending_for_state(lp)
		and p1.cooldown_remaining_for_state(lp) == 0
		and p1.cooldown_allows_state(lp),
		"contato: whiff limpa a pendencia sem cooldown")

	# Contato hit: timer arma ao conectar.
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	var armou := false
	for i in 60:
		await passo()
		if p1.cooldown_remaining_for_state(lp) > 0:
			armou = true
			break
	check(armou and not p1.cooldown_is_pending_for_state(lp),
		"contato: hit arma o timer")

	# Contato block: timer arma ao ser defendido.
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	armou = false
	for i in 60:
		await passo(Vector2(1, 0))
		if p1.cooldown_remaining_for_state(lp) > 0:
			armou = true
			break
	check(armou, "contato: block arma o timer")
	limpa_cd(p1, "StandLightPunch")

	# Fim do projetil: pendente enquanto voa, timer ao sumir.
	set_cd(p1, "StandHadoukenLight", 90, "", "fim_projetil")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandHadoukenLight", {})
	check(p1.cooldown_is_pending_for_state(had),
		"fim_projetil: pendente ao usar")
	await espera_idle(p1, 240)
	check(p1.cooldown_is_pending_for_state(had)
		and not p1.cooldown_allows_state(had),
		"fim_projetil: bloqueia enquanto o projetil voa")
	armou = false
	for i in 240:
		await passo()
		if p1.cooldown_remaining_for_state(had) > 0:
			armou = true
			break
	check(armou and not p1.cooldown_is_pending_for_state(had),
		"fim_projetil: timer arma quando o projetil some")
	limpa_cd(p1, "StandHadoukenLight")

	# Contato de projetil que sai sem conectar limpa.
	set_cd(p1, "StandHadoukenLight", 60, "", "contato")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandHadoukenLight", {})
	p1.notify_cooldown_projectile_end("StandHadoukenLight")
	check(not p1.cooldown_is_pending_for_state(had)
		and p1.cooldown_remaining_for_state(had) == 0,
		"contato: projetil sem conectar limpa sem cooldown")
	limpa_cd(p1, "StandHadoukenLight")

	# Recusa nao gasta medidor nem carga direcional.
	set_cd(p1, "StandHadoukenLight", 300, "", "uso")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandHadoukenLight", {})
	await espera_idle(p1, 240)
	var meter = p1.get_component("MeterBar")
	meter.current_value = 50.0
	var buffer = p1.get_component("InputBufferComponent")
	buffer.charge._dir_charge_time["B"] = 1000.0
	p1.root_fsm.change_state("StandHadoukenLight", {})
	check(folha(p1) == "IdleState"
		and float(meter.current_value) == 50.0
		and buffer.charge.is_dir_charge_ready("B", 600.0),
		"recusa nao gasta medidor nem carga")
	check(not p1.cooldown_allows_query(
		{"type": "hadouken", "strength": "light",
		"stance": "ground"}),
		"query do blast recusada em cooldown (carga intacta)")
	limpa_cd(p1, "StandHadoukenLight")

	# Reset de round zera timers e pendencias.
	set_cd(p1, "StandLightPunch", 300, "", "uso")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	await espera_idle(p1)
	check(p1.cooldown_remaining_for_state(lp) > 0,
		"reset: timer ativo antes do reset de round")
	mm.reset_positions()
	check(p1.cooldown_timers.is_empty()
		and p1.cooldown_pending.is_empty()
		and p1.cooldown_allows_state(lp),
		"reset de round zera o cooldown")
	limpa_cd(p1, "StandLightPunch")

	# Painel F11: frames/grupo/gatilho/restante/pendente.
	mm.set_frame_data_enabled(true)
	set_cd(p1, "StandLightPunch", 45, "soco", "contato")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 3:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(int(snap["cooldown_frames"]) == 45
		and String(snap["cooldown_group"]) == "soco"
		and String(snap["cooldown_start"]) == "contato"
		and bool(snap["cooldown_pending"]),
		"F11: frames/grupo/gatilho/pendente no snapshot")
	check("cooldown 45f grupo soco gatilho contato restante 0 pendente"
		in mm.frame_data_text(),
		"F11: texto mostra o cooldown")
	limpa_cd(p1, "StandLightPunch")
	mm.set_frame_data_enabled(false)

	# Snapshot/rollback: timer e pendencia restauram e a
	# re-simulacao converge.
	set_cd(p1, "StandHeavyPunch", 600, "", "uso")
	set_cd(p1, "StandLightPunch", 60, "", "contato")
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p1.root_fsm.change_state("StandHeavyPunch", {})
	await espera_idle(p1)
	p1.root_fsm.change_state("StandLightPunch", {})
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var timer_foto: int = p1.cooldown_remaining_for_state(hpunch)
	check(timer_foto > 0 and p1.cooldown_is_pending_for_state(lp),
		"snapshot: timer e pendencia ativos na foto")
	var hashes1: Array = []
	for i in 20:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot do cooldown restaurado")
	check(p1.cooldown_remaining_for_state(hpunch) == timer_foto
		and p1.cooldown_is_pending_for_state(lp),
		"restore volta timer e pendencia")
	var hashes2: Array = []
	for i in 20:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")
	limpa_cd(p1, "StandHeavyPunch")
	limpa_cd(p1, "StandLightPunch")

	SimClock.disable_virtual()
	print("COOLDOWN: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
