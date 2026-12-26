extends SceneTree
# Orcamento de combo no defensor (versao do autor, sem botao
# de burst, aprovada em 2026-12-26 a partir do Undizzy/Drama
# do Skullgirls): combo_budget_cost no .tres padrao 0 nos 64
# golpes reais e fatores 1.0 nos personagens reais; sintetico
# acumula so em hit (block/whiff nao), decai so apos frames
# livre em neutro, reset com medidor no teto tira menos dano
# e afasta mais, no canto quem recua e o atacante, validador
# de faixa, leitura no painel F11 e snapshot/rollback.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_orcamento_combo.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_combo_budget.gd")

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

func passo() -> void:
	override_dir(p1, Vector2.ZERO)
	override_dir(p2, Vector2.ZERO)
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

func hp(fighter) -> int:
	return int(fighter.get_component("HealthComponent").current_health)

func limpa_hitstop() -> void:
	for f in [p1, p2]:
		var hs = f.get_component("HitstopComponent")
		if hs:
			hs.time_left = 0.0

# Volta os dois pra Idle nas posicoes dadas, vida cheia,
# scaling zerado. O medidor do p2 quem manda e o teste.
func prepara(pos1: Vector2, pos2: Vector2) -> void:
	p1.set_sim_position(pos1)
	p2.set_sim_position(pos2)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.reset_combo_budget()
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	p2.get_component("HealthComponent").heal(10000)
	p2.get_component("ScalingComboComponent").reset_combo()
	limpa_hitstop()

# Hit direto na hurtbox do p2 com a hitbox do p1 configurada
# (mesmo caminho de resolucao do StrikeResolver, sem depender
# de overlap). Devolve o dano que entrou.
func golpe_direto(cost: int, damage: int = 100,
		knockback: Vector2 = Vector2(200, 0),
		blocking: bool = false) -> int:
	var hitbox = p1.get_component("HitboxComponent")
	hitbox.fighter = p1
	hitbox.damage = damage
	hitbox.hitstun_duration = 0.3
	hitbox.hitstop_duration = 0.0
	hitbox.knockback_force = knockback
	hitbox.attack_level = "mid"
	hitbox.is_throw = false
	hitbox.combo_budget_cost = cost
	var facing = p2.get_component("FacingComponent")
	if facing and facing.has_method("set_facing"):
		facing.set_facing(-1.0)
	# p2 encarando pra esquerda: tras e +x.
	override_dir(p2, Vector2(1, 0) if blocking else Vector2.ZERO)
	var antes := hp(p2)
	p2.get_component("HurtboxComponent")._process_strike(hitbox)
	limpa_hitstop()
	return antes - hp(p2)

func _init() -> void:
	# --- Dados reais: tudo neutro, validador limpo ---
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de orcamento do projeto sem erros (%s)"
		% str(projeto["errors"]))
	check(int(projeto["moves"]) == 64
		and int(projeto["com_custo"]) == 0
		and int(projeto["characters"]) == 2
		and int(projeto["com_fator"]) == 0,
		"64 golpes custo 0, 2 personagens fator neutro")
	var dir := DirAccess.open("res://data/moves")
	var todos_zero := true
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			var md = load("res://data/moves/" + nome)
			if int(md.combo_budget_cost) != 0:
				todos_zero = false
	check(todos_zero,
		"todo golpe real declara combo_budget_cost 0")

	# --- Validador pega erros plantados ---
	var moves_ok := [{"name": "sintetico.tres", "cost": 25}]
	var chars_ok := [{"name": "sintetico.tres", "cap": 100,
		"neutral_frames": 30, "decay_per_frame": 2,
		"damage_factor": 0.5, "pushback_factor": 1.5}]
	check(Validator.validate_data(moves_ok, chars_ok)["errors"].is_empty(),
		"validador: sintetico valido passa")
	var ruim: Array = moves_ok.duplicate(true)
	ruim[0]["cost"] = -1
	check(_has(Validator.validate_data(ruim, chars_ok)["errors"],
		"fora da faixa"),
		"validador: custo negativo e erro")
	ruim = moves_ok.duplicate(true)
	ruim[0]["cost"] = null
	check(_has(Validator.validate_data(ruim, chars_ok)["errors"],
		"ausente ou nao numerico"),
		"validador: custo ausente e erro")
	var chars_ruim: Array = chars_ok.duplicate(true)
	chars_ruim[0]["cap"] = 0
	check(_has(Validator.validate_data(moves_ok, chars_ruim)["errors"],
		"combo_budget_cap"),
		"validador: teto 0 e erro")
	chars_ruim = chars_ok.duplicate(true)
	chars_ruim[0]["damage_factor"] = 1.5
	check(_has(Validator.validate_data(moves_ok, chars_ruim)["errors"],
		"damage_factor"),
		"validador: fator de dano acima de 1 e erro")
	chars_ruim = chars_ok.duplicate(true)
	chars_ruim[0]["pushback_factor"] = 0.5
	check(_has(Validator.validate_data(moves_ok, chars_ruim)["errors"],
		"pushback_factor"),
		"validador: fator de pushback abaixo de 1 e erro")
	chars_ruim = chars_ok.duplicate(true)
	chars_ruim[0]["decay_per_frame"] = 0
	check(_has(Validator.validate_data(moves_ok, chars_ruim)["warnings"],
		"nunca esvazia"),
		"validador: decaimento 0 e aviso")

	# --- Cena: espelho Balanced, p2 com parametros sinteticos ---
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
	var sintetico = load(
		"res://data/characters/balanced.tres").duplicate()
	sintetico.combo_budget_cap = 100
	sintetico.combo_budget_neutral_frames = 5
	sintetico.combo_budget_decay_per_frame = 10
	sintetico.combo_budget_damage_factor = 0.5
	sintetico.combo_budget_pushback_factor = 1.5
	p2.apply_character(sintetico)
	for i in 3:
		await passo()

	# Acumulo: dois hits de custo 60 enchem 120; o hit que
	# cruza o teto ainda rende normal, o seguinte ja cai.
	prepara(Vector2(600, 920), Vector2(760, 920))
	p2.reset_combo_budget()
	var dano1 := golpe_direto(60)
	check(dano1 == 100 and p2.combo_budget_meter == 60,
		"hit acumula custo no defensor (dano %d, medidor %d)"
		% [dano1, p2.combo_budget_meter])
	prepara(Vector2(600, 920), Vector2(760, 920))
	var dano2 := golpe_direto(60)
	check(dano2 == 100 and p2.combo_budget_meter == 120
		and p2.combo_budget_above_cap(),
		"hit que cruza o teto rende normal e enche 120")
	prepara(Vector2(600, 920), Vector2(760, 920))
	var dano3 := golpe_direto(10)
	check(dano3 == 50 and p2.combo_budget_meter == 130,
		"reset com medidor no teto tira metade (dano %d)" % dano3)
	check(absf(p2.velocity.x - 300.0) < 1.0,
		"pushback acima do teto x1.5 (vel %.0f)" % p2.velocity.x)
	var hurt = p2.get_component("HurtboxComponent")
	check(hurt.last_combo_budget_above_cap
		and hurt.last_combo_budget_corner_transfer == 0.0,
		"meio da tela: sem transferencia pro atacante")

	# Block nao acumula nem sofre fator (chip normal).
	prepara(Vector2(600, 920), Vector2(760, 920))
	p2.combo_budget_meter = 50
	var chip := golpe_direto(60, 100, Vector2(200, 0), true)
	check(chip == 10 and p2.combo_budget_meter == 50,
		"block nao acumula (chip %d, medidor %d)"
		% [chip, p2.combo_budget_meter])

	# Decaimento: so apos 5 frames livre em neutro, 10/frame.
	prepara(Vector2(600, 920), Vector2(1200, 920))
	p2.combo_budget_meter = 50
	p2.combo_budget_neutral_count = 0
	for i in 5:
		await passo()
	check(p2.combo_budget_meter == 50,
		"sem decair nos frames de neutro declarados")
	await passo()
	check(p2.combo_budget_meter == 40,
		"decai apos o neutro declarado (medidor %d)"
		% p2.combo_budget_meter)
	for i in 10:
		await passo()
	check(p2.combo_budget_meter == 0,
		"medidor esvazia por completo em neutro")
	prepara(Vector2(600, 920), Vector2(760, 920))
	var dano_normal := golpe_direto(10)
	check(dano_normal == 100
		and absf(p2.velocity.x - 200.0) < 1.0,
		"apos esvaziar, dano e pushback normais")

	# Canto: defensor encostado na parede direita, quem recua
	# e o atacante.
	prepara(Vector2(1715, 920), Vector2(1875, 920))
	p2.combo_budget_meter = 120
	var dano_canto := golpe_direto(10)
	check(dano_canto == 50
		and hurt.last_combo_budget_corner_transfer > 0.9
		and p1.combo_budget_recoil_frames_left > 0
		and p1.combo_budget_recoil_velocity_x < 0.0,
		"canto transfere o afastamento extra pro atacante")
	var x_antes: float = p1.global_position.x
	for i in 18:
		await passo()
	check(p1.global_position.x < x_antes - 5.0,
		"atacante recua no canto (%.0f -> %.0f)"
		% [x_antes, p1.global_position.x])
	check(p2.global_position.x <= 1878.0,
		"defensor nao atravessa a parede (x %.0f)"
		% p2.global_position.x)

	# Whiff nao acumula: golpe real com custo sintetico no
	# estado, defensor longe, medidor intacto.
	var st = estado(p1, "StandLightPunch")
	st.combo_budget_cost = 60
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.reset_combo_budget()
	p1.root_fsm.change_state("StandLightPunch", {})
	var hitbox = p1.get_component("HitboxComponent")
	check(int(hitbox.combo_budget_cost) == 60,
		"custo do estado chega na hitbox corpo-a-corpo")
	for i in 60:
		await passo()
		if folha(p1) != "StandLightPunch":
			break
	check(p2.combo_budget_meter == 0,
		"whiff nao acumula no defensor")
	st.combo_budget_cost = 0

	# Projétil acumula: hadouken sintetico custo 60 conecta.
	var proj_st = estado(p1, "StandHadoukenLight")
	proj_st.combo_budget_cost = 60
	prepara(Vector2(600, 920), Vector2(1000, 920))
	p2.reset_combo_budget()
	p1.root_fsm.change_state("StandHadoukenLight", {})
	var conectou := false
	for i in 120:
		await passo()
		if p2.combo_budget_meter > 0:
			conectou = true
			break
	check(conectou and p2.combo_budget_meter == 60,
		"projétil acumula o custo ao acertar (medidor %d)"
		% p2.combo_budget_meter)
	proj_st.combo_budget_cost = 0

	# Painel F11: medidor/teto/custo/fatores do defensor.
	mm.set_frame_data_enabled(true)
	st.combo_budget_cost = 25
	prepara(Vector2(600, 920), Vector2(1700, 920))
	p2.combo_budget_meter = 120
	p2.combo_budget_neutral_count = 0
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 5:
		await passo()
	var snap: Dictionary = mm.frame_data_snapshot()
	check(int(snap["combo_budget_meter"]) == 120
		and int(snap["combo_budget_cap"]) == 100
		and int(snap["combo_budget_cost"]) == 25
		and float(snap["combo_budget_damage_factor"]) == 0.5
		and float(snap["combo_budget_pushback_factor"]) == 1.5,
		"F11: medidor/teto/custo/fatores no snapshot")
	check("orcamento combo defensor 120/100 custo 25 dano x0.50 pushback x1.50"
		in mm.frame_data_text(),
		"F11: texto mostra o orcamento do defensor")
	st.combo_budget_cost = 0
	mm.set_frame_data_enabled(false)

	# Snapshot/rollback: medidor, contador de neutro e recuo
	# restauram e a re-simulacao converge.
	prepara(Vector2(900, 920), Vector2(1200, 920))
	p2.combo_budget_meter = 120
	p2.combo_budget_neutral_count = 3
	p1.start_combo_budget_recoil(-100.0, 13)
	for i in 3:
		await passo()
	var foto: Dictionary = StateSnapshotScript.capture(mm)
	var meter_foto: int = p2.combo_budget_meter
	var count_foto: int = p2.combo_budget_neutral_count
	var recoil_foto: int = p1.combo_budget_recoil_frames_left
	var hashes1: Array = []
	for i in 20:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, foto),
		"snapshot do orcamento restaurado")
	check(p2.combo_budget_meter == meter_foto
		and p2.combo_budget_neutral_count == count_foto
		and p1.combo_budget_recoil_frames_left == recoil_foto,
		"restore volta medidor/contador/recuo (%d/%d/%d)"
		% [meter_foto, count_foto, recoil_foto])
	var hashes2: Array = []
	for i in 20:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")

	SimClock.disable_virtual()
	print("ORCAMENTO-COMBO: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
