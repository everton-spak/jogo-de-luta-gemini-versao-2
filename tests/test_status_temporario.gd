extends SceneTree
# Status temporario declarativo empilhavel (ideia do
# Persona 4 Arena Ultimax, ailments, aprovada em
# 2026-12-29): status_id/status_duration_frames/
# status_clear_on_hit no .tres, padrao desligado nos 64
# golpes reais; regra/parametros no CharacterData
# (maximo 3 simultaneos, refresh pela maior duracao,
# mais antigo sai); efeitos veneno (tick sem matar),
# trava_movimento (multiplicador Walk/Run) e
# dreno_medidor (transfere pro oponente); aplica so no
# contato limpo e no grab (block/tech nao, trade aplica
# nos dois); afetado limpa clear_on_hit ao acertar limpo
# (block/trade nao limpam); condicoes tem_* leem o status;
# validador, F11 e snapshot/rollback.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_status_temporario.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_status.gd")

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
	p1.reset_statuses()
	p2.reset_statuses()
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	p1.get_component("HealthComponent").heal(10000)
	p2.get_component("HealthComponent").heal(10000)
	p2.get_component("ScalingComboComponent").reset_combo()
	p2.get_component("HurtboxComponent").last_status_applied = ""
	limpa_hitstop()

func set_status(fighter, nome: String, sid: String,
		duracao: int, clear: bool = true) -> void:
	var st = estado(fighter, nome)
	st.status_id = sid
	st.status_duration_frames = duracao
	st.status_clear_on_hit = clear

func limpa_status(fighter, nome: String) -> void:
	set_status(fighter, nome, "", 0, true)

func hp(fighter) -> int:
	return int(fighter.get_component(
		"HealthComponent").current_health)

func espera_idle(fighter, maximo: int = 240) -> void:
	for i in maximo:
		if folha(fighter) == "IdleState":
			return
		await passo()

func _init() -> void:
	# --- Dados reais: tudo desligado, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de status do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["ativos"]) == 0
		and int(projeto["characters"]) == 2,
		"64 golpes, nenhum status ativo, 2 personagens")
	var dir := DirAccess.open("res://data/moves")
	var todos_neutros := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if String(md.status_id) != "" \
					or int(md.status_duration_frames) != 0 \
					or not bool(md.status_clear_on_hit):
				todos_neutros = false
	check(todos_neutros,
		"todo golpe real declara status desligado")

	# --- Validador pega erros plantados ---
	var ok_moves := [
		{"name": "a.tres", "status_id": "veneno",
			"duration": 240, "clear_on_hit": true},
		{"name": "b.tres", "status_id": "",
			"duration": 0, "clear_on_hit": true},
	]
	var ok_chars := [{"character_id": "x",
		"max_simultaneous": 3,
		"effects": {"veneno": {
			"tick_interval_frames": 60, "tick_damage": 5},
			"trava_movimento": {"speed_multiplier": 0.5},
			"dreno_medidor": {
				"tick_interval_frames": 60,
				"amount": 5.0}}}]
	check(Validator.validate_data(ok_moves,
		ok_chars)["errors"].is_empty(),
		"validador: sintetico valido passa")
	var ruim: Array = ok_moves.duplicate(true)
	ruim[0]["status_id"] = "panic"
	check(_has(Validator.validate_data(ruim,
		ok_chars)["errors"], "status_id"),
		"validador: id desconhecido e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["duration"] = 3601
	check(_has(Validator.validate_data(ruim,
		ok_chars)["errors"], "fora da faixa"),
		"validador: duracao acima de 3600 e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["duration"] = -1
	check(_has(Validator.validate_data(ruim,
		ok_chars)["errors"], "fora da faixa"),
		"validador: duracao negativa e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["clear_on_hit"] = "sim"
	check(_has(Validator.validate_data(ruim,
		ok_chars)["errors"], "status_clear_on_hit"),
		"validador: clear nao booleano e erro")
	ruim = ok_moves.duplicate(true)
	ruim[0]["duration"] = 0
	check(_has(Validator.validate_data(ruim,
		ok_chars)["warnings"], "nunca aplica"),
		"validador: id com duracao 0 e aviso")
	var ruim_chars: Array = ok_chars.duplicate(true)
	ruim_chars[0]["max_simultaneous"] = 0
	check(_has(Validator.validate_data(ok_moves,
		ruim_chars)["errors"], "fora da faixa"),
		"validador: maximo simultaneo 0 e erro")
	ruim_chars = ok_chars.duplicate(true)
	ruim_chars[0]["effects"]["trava_movimento"][
		"speed_multiplier"] = 1.5
	check(_has(Validator.validate_data(ok_moves,
		ruim_chars)["errors"], "fora da faixa"),
		"validador: speed_multiplier acima de 1.0 e erro")
	ruim_chars = ok_chars.duplicate(true)
	ruim_chars[0]["effects"]["veneno"][
		"tick_interval_frames"] = 0
	check(_has(Validator.validate_data(ok_moves,
		ruim_chars)["errors"], "fora da faixa"),
		"validador: tick_interval 0 e erro")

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

	# Empilhamento puro: maximo 3, refresh pela maior
	# duracao, quarto empurra o mais antigo.
	prepara(Vector2(600, 920), Vector2(1700, 920))
	check(p2.apply_status("veneno", 240, true)
		and p2.has_status("veneno")
		and p2.status_remaining("veneno") == 240,
		"aplica veneno com a duracao declarada")
	check(not p2.apply_status("", 240, true)
		and not p2.apply_status("panic", 240, true)
		and not p2.apply_status("veneno", 0, true),
		"id vazio/desconhecido/duracao 0 nao aplica")
	p2.active_statuses[0]["remaining"] = 100
	p2.apply_status("veneno", 240, true)
	check(p2.status_remaining("veneno") == 240
		and p2.active_statuses.size() == 1,
		"refresh usa a maior duracao sem duplicar")
	p2.active_statuses[0]["remaining"] = 300
	p2.apply_status("veneno", 240, true)
	check(p2.status_remaining("veneno") == 300,
		"refresh nao encurta duracao maior restante")
	p2.apply_status("trava_movimento", 240, true)
	p2.apply_status("dreno_medidor", 240, false)
	check(p2.active_statuses.size() == 3,
		"tres status diferentes coexistem (maximo 3)")
	# Com o maximo cheio, reaplicar existente nao expulsa
	# ninguem; um quarto diferente expulsaria o mais
	# antigo (so ha 3 ids: simula maximo 2 no dado).
	p2.character_data.status_max_simultaneous = 2
	p2.reset_statuses()
	p2.apply_status("veneno", 240, true)
	p2.apply_status("trava_movimento", 240, true)
	p2.apply_status("dreno_medidor", 240, true)
	check(p2.active_statuses.size() == 2
		and not p2.has_status("veneno")
		and p2.has_status("trava_movimento")
		and p2.has_status("dreno_medidor"),
		"acima do maximo, o mais antigo sai")
	p2.character_data.status_max_simultaneous = 3
	p2.reset_statuses()

	# Condicoes nomeadas leem o status.
	p2.apply_status("veneno", 240, true)
	check(p2.check_condition("tem_veneno")
		and not p2.check_condition("tem_trava_movimento"),
		"condicao tem_veneno le o status ativo")
	p2.reset_statuses()
	check(not p2.check_condition("tem_veneno"),
		"sem status, tem_veneno e falso")

	# Expiracao por frames inteiros.
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.apply_status("trava_movimento", 30, true)
	for i in 29:
		await passo()
	check(p2.has_status("trava_movimento"),
		"status vivo antes de expirar")
	for i in 3:
		await passo()
	check(not p2.has_status("trava_movimento")
		and p2.active_statuses.is_empty(),
		"status expira ao zerar o timer")

	# Veneno: tick a cada 60f, sem matar (para em 1 HP).
	prepara(Vector2(600, 920), Vector2(1700, 920))
	var hp_antes := hp(p2)
	p2.apply_status("veneno", 240, true)
	for i in 61:
		await passo()
	check(hp_antes - hp(p2) == 5,
		"veneno tira tick_damage em 60f (%d)"
		% (hp_antes - hp(p2)))
	p2.get_component("HealthComponent").current_health = 3
	for i in 61:
		await passo()
	check(hp(p2) == 1,
		"veneno nao mata: para em 1 HP (%d)" % hp(p2))

	# Dreno: transfere medidor pro oponente no tick.
	prepara(Vector2(600, 920), Vector2(1700, 920))
	var bar2 = p2.get_component("MeterBar")
	var bar1 = p1.get_component("MeterBar")
	bar2.current_value = 50.0
	bar1.current_value = 10.0
	p2.apply_status("dreno_medidor", 240, true)
	for i in 61:
		await passo()
	check(bar2.current_value == 45.0
		and bar1.current_value == 15.0,
		"dreno transfere 5 de medidor pro oponente (%.0f/%.0f)"
		% [bar2.current_value, bar1.current_value])

	# Trava: multiplicador de velocidade declarado.
	prepara(Vector2(600, 920), Vector2(1700, 920))
	check(p2.status_speed_multiplier() == 1.0,
		"sem trava, multiplicador de velocidade e 1.0")
	p2.apply_status("trava_movimento", 240, true)
	check(p2.status_speed_multiplier() == 0.5,
		"trava_movimento multiplica velocidade por 0.5")

	# Aplicacao integrada: LP limpo aplica no defensor.
	set_status(p1, "StandLightPunch", "veneno", 240, true)
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	var aplicou := false
	for i in 60:
		await passo()
		if p2.has_status("veneno"):
			aplicou = true
			break
	check(aplicou
		and p2.get_component("HurtboxComponent") \
			.last_status_applied == "veneno",
		"contato limpo aplica o status no defensor")
	limpa_status(p1, "StandLightPunch")

	# Block nao aplica.
	set_status(p1, "StandLightPunch", "veneno", 240, true)
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 40:
		await passo(Vector2(1, 0))
	await espera_idle(p1)
	check(not p2.has_status("veneno"),
		"block nao aplica status")
	limpa_status(p1, "StandLightPunch")

	# Limpeza ao acertar: afetado acerta limpo e se livra
	# do clear_on_hit; o sem clear fica.
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.apply_status("veneno", 600, true)
	p1.apply_status("dreno_medidor", 600, false)
	p1.root_fsm.change_state("StandLightPunch", {})
	var limpou := false
	for i in 60:
		await passo()
		if not p1.has_status("veneno"):
			limpou = true
			break
	check(limpou and p1.has_status("dreno_medidor"),
		"acertar limpo limpa clear_on_hit e mantem o resto")

	# Block do afetado nao limpa: p1 envenenado, golpe
	# dele e bloqueado, veneno continua.
	prepara(Vector2(600, 920), Vector2(740, 920))
	p1.apply_status("veneno", 600, true)
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 40:
		await passo(Vector2(1, 0))
	await espera_idle(p1)
	check(p1.has_status("veneno"),
		"golpe bloqueado nao limpa o status do atacante")

	# Throw: grab conectado aplica no defensor.
	set_status(p1, "NormalThrowState", "trava_movimento",
		240, true)
	prepara(Vector2(600, 920), Vector2(700, 920))
	p1.root_fsm.change_state("NormalThrowState", {})
	var grab_aplicou := false
	for i in 90:
		await passo()
		if p2.has_status("trava_movimento"):
			grab_aplicou = true
			break
	check(grab_aplicou,
		"grab conectado aplica o status no defensor")
	limpa_status(p1, "NormalThrowState")

	# Reset de round limpa os dois lados.
	p1.apply_status("veneno", 600, true)
	p2.apply_status("trava_movimento", 600, true)
	mm.reset_positions()
	check(p1.active_statuses.is_empty()
		and p2.active_statuses.is_empty(),
		"reset de round limpa os status")

	# Painel F11: status do golpe e ativos do defensor.
	mm.set_frame_data_enabled(true)
	set_status(p1, "StandLightPunch", "veneno", 240, true)
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.apply_status("trava_movimento", 180, true)
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 3:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(String(snap["status_id"]) == "veneno"
		and int(snap["status_duration"]) == 240
		and bool(snap["status_clear_on_hit"])
		and String(snap["status_defender"]) \
			.contains("trava_movimento"),
		"F11: status do golpe e do defensor no snapshot")
	check("status veneno 240f limpa-ao-acertar sim | defensor: trava_movimento"
		in mm.frame_data_text(),
		"F11: texto mostra o status")
	limpa_status(p1, "StandLightPunch")
	mm.set_frame_data_enabled(false)

	# Snapshot/rollback: lista ordenada/timers restauram
	# e a re-simulacao converge (veneno tickando).
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.apply_status("veneno", 240, true)
	p2.apply_status("trava_movimento", 180, false)
	for i in 30:
		await passo()
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 40:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot do status restaurado")
	check(p2.active_statuses.size() == 2
		and p2.status_remaining("veneno") > 180
		and p2.status_remaining("trava_movimento") > 120,
		"restore volta status e timers (%s)"
		% p2.status_hash_part())
	var hashes2: Array = []
	for i in 40:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")

	SimClock.disable_virtual()
	print("STATUS TEMPORARIO: %d checagens, %d falhas"
		% [total, falhas])
	quit(1 if falhas > 0 else 0)
