extends SceneTree
# Registro de condicoes nomeadas com escopo (ideia do Fray,
# aprovada em 2026-12-24): condicoes declaradas em dados
# (global no CharacterData, sobrescrita local por stance com
# override declarado), inversao e referencia explicita ao
# global, pre-requisito (so permite) separado de avanco
# (dispara sozinho: aterrissagem via no_chao), validador
# pegando erro plantado. Balanced/Zoner declaram o padrao
# sem sobrescrita: comportamento identico.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_condicoes_nomeadas.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_conditions.gd")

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

func _init() -> void:
	# --- Dados reais: padrao declarado, sem sobrescrita ---
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced.conditions.size() == 9
		and zoner.conditions.size() == 9,
		"balanced/zoner declaram as 9 condicoes padrao (6 + tem_*)")
	check(balanced.stance_condition_overrides.is_empty()
		and zoner.stance_condition_overrides.is_empty(),
		"sem sobrescrita local nos dois (so escopo global)")
	check(balanced.condition_usage["advance"] == ["no_chao"],
		"no_chao e o avanco declarado; resto pre-requisito")
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de condicoes do projeto sem erros (%s)"
		% str(projeto["errors"]))

	# --- Validador pega erros plantados ---
	var base_char := {
		"character_id": "sintetico",
		"conditions": {
			"no_chao": {"source": "on_floor"},
			"medidor_cheio": {"source": "meter_at_least",
				"amount": 100.0},
		},
		"overrides": {},
		"usage": {"prerequisite": ["medidor_cheio"],
			"advance": ["no_chao"]},
		"stance_ids": ["alta", "baixa"],
	}
	check(Validator.validate_data([base_char])["errors"].is_empty(),
		"validador: dado sintetico valido passa")
	var ruim: Dictionary = base_char.duplicate(true)
	ruim["usage"]["advance"] = ["condicao_fantasma"]
	check(_has(Validator.validate_data([ruim])["errors"],
		"condicao desconhecida em advance"),
		"validador: condicao desconhecida no uso e erro")
	ruim = base_char.duplicate(true)
	ruim["usage"]["prerequisite"] = ["medidor_cheio", "no_chao"]
	check(_has(Validator.validate_data([ruim])["errors"],
		"condicao duplicada no uso"),
		"validador: condicao duplicada no uso e erro")
	ruim = base_char.duplicate(true)
	ruim["conditions"]["no_chao"] = {"source": "fonte_fantasma"}
	check(_has(Validator.validate_data([ruim])["errors"],
		"fonte invalida"),
		"validador: fonte invalida e erro")
	ruim = base_char.duplicate(true)
	ruim["conditions"]["no_ar"] = {"source": "not",
		"condition": "fantasma"}
	ruim["usage"]["prerequisite"].append("no_ar")
	check(_has(Validator.validate_data([ruim])["errors"],
		"condicao desconhecida referenciada"),
		"validador: referencia desconhecida (not) e erro")
	ruim = base_char.duplicate(true)
	ruim["overrides"] = {"baixa": {"medidor_cheio":
		{"source": "meter_at_least", "amount": 10.0}}}
	check(_has(Validator.validate_data([ruim])["errors"],
		"sombreamento nao declarado"),
		"validador: sobrescrita sem override=true e erro")
	ruim = base_char.duplicate(true)
	ruim["overrides"] = {"fantasma": {"medidor_cheio":
		{"source": "meter_at_least", "amount": 10.0,
			"override": true}}}
	check(_has(Validator.validate_data([ruim])["errors"],
		"sobrescrita em stance inexistente"),
		"validador: sobrescrita em stance inexistente e erro")
	ruim = base_char.duplicate(true)
	ruim["overrides"] = {"baixa": {"fantasma":
		{"source": "on_floor", "override": true}}}
	check(_has(Validator.validate_data([ruim])["errors"],
		"inexistente no global"),
		"validador: sobrescrita de condicao inexistente e erro")

	# --- Cena: resolucao global/local, inversao, referencia ---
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
	p1.global_position = Vector2(600, 920)
	p2.global_position = Vector2(1200, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	for i in 4:
		await passo()
	p1.root_fsm.change_state("IdleState", {})

	# Sintetico: duas stances, baixa sobrescreve medidor_cheio
	# (100 global -> 10 local), mais inversao e referencia global.
	var sintetico = balanced.duplicate(true)
	sintetico.character_id = "sintetico"
	sintetico.initial_stance = "alta"
	sintetico.stances = {
		"alta": {"name": "Alta", "moves": ["StandLightPunch"]},
		"baixa": {"name": "Baixa", "moves": ["CrouchHeavyKick"]},
	}
	sintetico.stance_universal_moves = ["NormalThrowState"]
	sintetico.conditions = balanced.conditions.duplicate(true)
	sintetico.conditions["no_ar"] = {"source": "not",
		"condition": "no_chao"}
	sintetico.conditions["medidor_global"] = {"source": "global",
		"condition": "medidor_cheio"}
	sintetico.condition_usage = {
		"prerequisite": ["em_neutro", "pode_trocar_stance",
			"golpe_no_pool", "medidor_cheio", "carga_pronta",
			"no_ar", "medidor_global"],
		"advance": ["no_chao"],
	}
	sintetico.stance_condition_overrides = {"baixa": {
		"medidor_cheio": {"source": "meter_at_least",
			"amount": 10.0, "override": true}}}
	p1.apply_character(sintetico)
	var meter = p1.get_component("MeterBar")
	meter.current_value = 50.0
	check(p1.current_stance_id == "alta"
		and not p1.check_condition("medidor_cheio"),
		"global: medidor 50 nao e cheio (limiar 100) na alta")
	check(p1.switch_stance("baixa")
		and p1.check_condition("medidor_cheio"),
		"local: baixa sobrescreve limiar pra 10, 50 e cheio")
	check(not p1.check_condition("medidor_global"),
		"referencia global ignora sobrescrita local")
	check(p1.switch_stance("alta")
		and not p1.check_condition("medidor_cheio"),
		"volta pra alta: limiar global vale de novo")
	check(p1.check_condition("no_chao")
		and not p1.check_condition("no_ar"),
		"no_chao verdadeiro no chao, inversao no_ar falsa")
	check(p1.check_condition("em_neutro")
		and p1.check_condition("pode_trocar_stance"),
		"em_neutro e pode_trocar_stance no Idle")
	check(p1.check_condition("golpe_no_pool",
			{"move": "StandLightPunch"})
		and not p1.check_condition("golpe_no_pool",
			{"move": "CrouchHeavyKick"}),
		"golpe_no_pool le o pool da stance atual")
	check(not p1.check_condition("condicao_fantasma"),
		"condicao desconhecida le falso, nao quebra")

	# Carga direcional pelo registro (contexto dir/msec).
	var charge = p1.get_component("ChargeTrackerComponent")
	charge._dir_charge_time["B"] = 700.0
	charge._dir_charge_time["D"] = 0.0
	check(p1.check_condition("carga_pronta",
			{"dir": "B", "msec": 600.0})
		and not p1.check_condition("carga_pronta",
			{"dir": "D", "msec": 600.0}),
		"carga_pronta le a carga direcional com contexto")
	charge._dir_charge_time["B"] = 0.0

	# Pre-requisito nao dispara sozinho; avanco dispara.
	meter.current_value = 100.0
	check(p1.check_condition("medidor_cheio")
		and not p1.condition_advance_ready("medidor_cheio"),
		"pre-requisito verdadeiro nao vira avanco")
	check(p1.condition_advance_ready("no_chao"),
		"avanco no_chao pronto com o lutador no chao")
	p1.root_fsm.change_state("StandLightPunch", {})
	check(not p1.check_condition("em_neutro")
		and not p1.check_condition("pode_trocar_stance"),
		"em ataque: em_neutro e pode_trocar falsos")
	p1.root_fsm.change_state("IdleState", {})

	# Avanco real: queda aterrissa sozinha via no_chao.
	p1.global_position = Vector2(600, 700)
	p1.velocity = Vector2(0, 600)
	p1.root_fsm.change_state("FallState", {})
	var pousou := false
	for i in 90:
		await passo()
		if folha(p1) in ["IdleState", "CrouchState"]:
			pousou = true
			break
	check(pousou, "FallState aterrissa pelo avanco no_chao")

	# Snapshot/rollback: condicao e leitura derivada, re-simulacao
	# apos restore converge com stance e medidor restaurados.
	p1.root_fsm.change_state("IdleState", {})
	meter.current_value = 50.0
	check(p1.switch_stance("baixa"), "troca pra baixa pro snapshot")
	var snap: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 30:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, snap),
		"snapshot restaurado")
	check(p1.current_stance_id == "baixa"
		and p1.check_condition("medidor_cheio"),
		"restore volta stance e leitura local da condicao")
	var hashes2: Array = []
	for i in 30:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")

	# Balanced/Zoner de volta: padrao global, comportamento igual.
	sim._apply_characters(0, 1)
	meter = p1.get_component("MeterBar")
	meter.current_value = 50.0
	check(p1.current_stance_id == "base"
		and not p1.check_condition("medidor_cheio")
		and p1.check_condition("golpe_no_pool",
			{"move": "CrouchHeavyKick"})
		and p2.check_condition("golpe_no_pool",
			{"move": "SuperThrowState"}),
		"balanced/zoner: condicoes padrao, golpes liberados")

	SimClock.disable_virtual()
	print("CONDICOES NOMEADAS: %d checagens, %d falhas"
		% [total, falhas])
	quit(1 if falhas > 0 else 0)
