extends SceneTree
# Dimensao de stance de combate declarada em dados (ideia do
# Black Trigram, aprovada em 2026-12-23): CharacterData declara
# stances, pool de golpes por stance, universais e estados de
# troca; a engine recusa golpe fora do pool e troca fora de
# estado neutro declarado; stance entra em snapshot/hash.
# Balanced/Zoner tem stance unica "base" com todos os golpes:
# comportamento identico. O lutador de duas stances aqui e
# sintetico, so pra provar a dimensao.
# Rode: godot --headless --fixed-fps 60 --path . --script res://tests/test_stance_declarada.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")
const Validator := preload("res://tools/validate_stances.gd")
const DebugOverlayScript := preload("res://components/debug/DebugOverlay.gd")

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
	# --- Dados reais: stance unica com todos os golpes ---
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced.stance_ids() == ["base"]
		and zoner.stance_ids() == ["base"],
		"balanced/zoner declaram stance unica base")
	check(balanced.initial_stance == "base"
		and zoner.initial_stance == "base",
		"stance inicial dos dois e base")
	check(balanced.stance_moves("base").size() == 33
		and zoner.stance_moves("base").size() == 33,
		"pool base tem os 33 golpes folha atuais")
	check(balanced.move_allowed_in_stance("SuperThrowState", "base")
		and zoner.move_allowed_in_stance("StandHadoukenLight", "base")
		and balanced.move_allowed_in_stance("HybridDashState", "base"),
		"golpes atuais permitidos na stance base")
	var projeto: Dictionary = Validator.validate_project()
	check(projeto["errors"].is_empty(),
		"validador de stances do projeto sem erros (%s)"
		% str(projeto["errors"]))

	# --- Validador pega erros plantados ---
	var moves := ["Jab", "Sweep"]
	var states := ["IdleState", "WalkState"]
	var base_char := {
		"character_id": "sintetico", "initial_stance": "alta",
		"stances": {"alta": {"name": "Alta", "moves": ["Jab"]},
			"baixa": {"name": "Baixa", "moves": ["Sweep"]}},
		"universal_moves": [], "switch_states": ["IdleState"],
	}
	check(Validator.validate_data([base_char], moves,
		states)["errors"].is_empty(),
		"validador: dado sintetico valido passa")
	var ruim: Dictionary = base_char.duplicate(true)
	ruim["initial_stance"] = "fantasma"
	check(_has(Validator.validate_data([ruim], moves,
		states)["errors"], "stance inicial inexistente"),
		"validador: stance inicial inexistente e erro")
	ruim = base_char.duplicate(true)
	ruim["stances"]["alta"]["moves"] = ["Jab", "GolpeFantasma"]
	check(_has(Validator.validate_data([ruim], moves,
		states)["errors"], "golpe do pool inexistente"),
		"validador: golpe fantasma no pool e erro")
	ruim = base_char.duplicate(true)
	ruim["stances"]["baixa"]["moves"] = []
	check(_has(Validator.validate_data([ruim], moves,
		states)["errors"], "stance vazia"),
		"validador: stance vazia e erro")
	ruim = base_char.duplicate(true)
	ruim["stances"]["baixa"]["moves"] = ["Jab"]
	check(_has(Validator.validate_data([ruim], moves,
		states)["errors"], "fora de qualquer pool"),
		"validador: golpe fora de qualquer pool e erro")
	ruim = base_char.duplicate(true)
	ruim["switch_states"] = ["EstadoFantasma"]
	check(_has(Validator.validate_data([ruim], moves,
		states)["errors"], "estado de troca inexistente"),
		"validador: estado de troca inexistente e erro")

	# --- Cena com lutador sintetico de duas stances ---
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

	var sintetico = balanced.duplicate(true)
	sintetico.character_id = "sintetico"
	sintetico.initial_stance = "alta"
	sintetico.stances = {
		"alta": {"name": "Alta", "moves": ["StandLightPunch"]},
		"baixa": {"name": "Baixa", "moves": ["CrouchHeavyKick"]},
	}
	sintetico.stance_universal_moves = ["NormalThrowState"]
	sintetico.stance_switch_states = ["IdleState", "WalkState",
		"RunState", "CrouchState"]
	p1.apply_character(sintetico)
	check(p1.current_stance_id == "alta",
		"apply_character entra na stance inicial")
	check(p1.stance_allows_move("StandLightPunch")
		and not p1.stance_allows_move("CrouchHeavyKick")
		and p1.stance_allows_move("NormalThrowState"),
		"pool da alta + universal, sweep fora")
	check(p1.switch_stance("baixa")
		and p1.current_stance_id == "baixa",
		"troca em neutro (Idle) permitida")
	check(p1.stance_allows_move("CrouchHeavyKick")
		and not p1.stance_allows_move("StandLightPunch")
		and p1.stance_allows_move("NormalThrowState"),
		"pool da baixa + universal, jab fora")
	check(not p1.switch_stance("fantasma"),
		"troca pra stance inexistente recusada")
	check(p1.switch_stance("alta"), "volta pra alta em neutro")

	# Gate: golpe fora do pool recusado, sem gastar meter.
	var meter = p1.get_component("MeterBar")
	meter.current_value = 50.0
	var query_sweep := {"type": "kick", "strength": "heavy",
		"stance": "crouch"}
	check(not p1.root_fsm.passes_cancel_gate(query_sweep),
		"gate recusa sweep fora do pool da alta")
	check(is_equal_approx(float(meter.current_value), 50.0)
		and folha(p1) == "IdleState",
		"recusa nao gasta meter nem entra em ataque")
	var query_jab := {"type": "punch", "strength": "light",
		"stance": "ground"}
	check(p1.root_fsm.passes_cancel_gate(query_jab),
		"gate libera jab do pool da alta")
	p1.root_fsm.change_state("CrouchHeavyKick", {})
	check(folha(p1) == "IdleState",
		"transicao direta fora do pool tambem recusada")

	# Troca recusada em ataque/hitstun/blockstun/K.O.
	p1.root_fsm.change_state("StandLightPunch", {})
	check(folha(p1) == "StandLightPunch"
		and not p1.switch_stance("baixa"),
		"troca recusada durante ataque")
	p1.root_fsm.change_state("HurtState", {})
	check(not p1.switch_stance("baixa"),
		"troca recusada em hitstun")
	p1.root_fsm.change_state("BlockState", {})
	check(not p1.switch_stance("baixa"),
		"troca recusada em blockstun")
	p1.root_fsm.change_state("KOState", {})
	check(not p1.switch_stance("baixa"),
		"troca recusada em K.O.")
	p1.root_fsm.change_state("IdleState", {})
	check(p1.switch_stance("baixa"), "troca volta a valer em neutro")

	# Hash muda com a stance; snapshot restaura a stance exata.
	var hash_baixa: String = StateHashScript.snapshot_hash(mm)
	check(p1.switch_stance("alta"), "troca pra alta pra comparar hash")
	var hash_alta: String = StateHashScript.snapshot_hash(mm)
	check(hash_alta != hash_baixa, "hash muda quando a stance muda")
	check(p1.switch_stance("baixa"), "volta pra baixa pro snapshot")
	var snap: Dictionary = StateSnapshotScript.capture(mm)
	var hashes1: Array = []
	for i in 30:
		await passo()
		hashes1.append(StateHashScript.snapshot_hash(mm))
	check(StateSnapshotScript.restore(mm, snap),
		"snapshot com stance restaurado")
	check(p1.current_stance_id == "baixa",
		"restore volta a stance exata do snapshot")
	var hashes2: Array = []
	for i in 30:
		await passo()
		hashes2.append(StateHashScript.snapshot_hash(mm))
	check(hashes2 == hashes1,
		"re-simulacao apos restore converge (hash identico)")

	# Reset de round volta pra stance inicial.
	mm._reset_single_fighter(p1, Vector2(600, 920), 1.0)
	check(p1.current_stance_id == "alta",
		"reset de round volta pra stance inicial")

	# Debug mostra a stance atual.
	var overlay = DebugOverlayScript.new()
	var texto: String = overlay._build_fighter_debug(p1, 0)
	check("Stance" in texto and "alta" in texto,
		"debug overlay mostra a stance atual")
	overlay.free()

	# Balanced/Zoner de volta: stance unica, tudo liberado.
	sim._apply_characters(0, 1)
	check(p1.current_stance_id == "base"
		and p2.current_stance_id == "base",
		"balanced/zoner voltam pra stance base")
	check(p1.stance_allows_move("CrouchHeavyKick")
		and p2.stance_allows_move("SuperThrowState"),
		"stance base libera os golpes atuais dos dois")

	SimClock.disable_virtual()
	print("STANCE DECLARADA: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
