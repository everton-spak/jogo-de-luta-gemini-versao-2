extends SceneTree
# Determinismo etapa 3 (ideia do DARKLINGS, aprovada pelo Everton
# em 2026-12-21): snapshot e restauracao do estado completo da
# luta (StateSnapshot.gd). Prova central: partida IA x IA seed
# fixa, snapshot no frame 300, continua ate 600 gravando hash;
# restaura o frame 300 e re-simula com a IA VIVA (nao inputs
# gravados: o estado/RNG da IA tambem volta) ate 600 com hash
# identico frame a frame, duas vezes do mesmo snapshot (a segunda
# de uma copia serializada via var_to_bytes). Cenarios forcados:
# golpe de projétil em recovery com projétil vivo (que acerta e
# gera hitstop na continuacao), snapshot durante hitstop, durante
# pausa de carga segurando o botao, durante a intro e durante o
# revive do treino (sequencias do MatchManager como contadores).
# Rode com --fixed-fps pra simular rapido:
# godot --headless --fixed-fps 60 --path . --script res://tests/test_snapshot.gd
const BalanceSim := preload("res://tools/balance_sim.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")
const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")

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

func hash_atual() -> String:
	return StateHashScript.snapshot_hash(mm)

func passo() -> void:
	await physics_frame
	SimClock.advance(1.0 / 60.0)

func override_zero(fighter) -> void:
	var inp = fighter.get_component("InputComponent")
	inp.override_active = true
	inp.override_direction = Vector2.ZERO
	inp.override_just_pressed = ""
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list = []
	inp.override_just_released_list = []

# Roda n frames com inputs zerados (held_p1 segurado nos primeiros
# held_frames), devolvendo o hash de cada frame.
func rodar_zerado(n: int, held_p1: String = "",
		held_frames: int = 0) -> Array:
	var hashes: Array = []
	for i in n:
		override_zero(p1)
		override_zero(p2)
		if held_p1 != "" and i < held_frames:
			p1.get_component("InputComponent").override_held_list = [held_p1]
		await passo()
		hashes.append(hash_atual())
	return hashes

func preparar_treino(p1_pos: Vector2, p2_pos: Vector2) -> void:
	if not mm.training_mode:
		mm.set_training_mode(true)
	sim._apply_characters(0, 1)
	mm.dummy_mode = 0
	mm.ai_enabled = false
	sim._reset_input_state(p1)
	sim._reset_input_state(p2)
	SimClock.enable_virtual(0)
	override_zero(p1)
	override_zero(p2)
	p1.global_position = p1_pos
	p2.global_position = p2_pos
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	p2.root_fsm.change_state("IdleState", {})
	for i in 4:
		override_zero(p1)
		override_zero(p2)
		await passo()
	p1.global_position = p1_pos
	p2.global_position = p2_pos
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO

func projeteis_vivos() -> Array:
	var out: Array = []
	for child in mm.get_parent().get_children():
		if child is HadoukenProjectile and child.is_active():
			out.append(child)
	return out

func _init() -> void:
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

	# ============================================================
	# Prova central: IA x IA 300 -> snapshot -> 600, restaura 2x
	# ============================================================
	sim._apply_characters(0, 1)
	mm.rounds_to_win = 2
	var ai1 = AIInputComponent.new()
	ai1.apply_level(2)
	ai1.set_seed(12345)
	ai1.apply_personality(p1.character_data)
	var ai2 = AIInputComponent.new()
	ai2.apply_level(2)
	ai2.set_seed(12345 + 7919)
	ai2.apply_personality(p2.character_data)
	if mm.phase == mm.Phase.SELECT:
		mm.confirm_selection()
	else:
		mm.start_new_match()
	sim._apply_characters(0, 1)
	sim._reset_input_state(p1)
	sim._reset_input_state(p2)
	SimClock.enable_virtual(0)

	var hashes: Array = []
	var snap: Dictionary = {}
	var hash_antes_captura := ""
	for i in 600:
		if mm.phase == mm.Phase.FIGHTING:
			sim._tick_ai_for(ai1, p1, p2)
			sim._tick_ai_for(ai2, p2, p1)
		else:
			sim._set_override(p1, Vector2.ZERO, "")
			sim._set_override(p2, Vector2.ZERO, "")
		await passo()
		hashes.append(hash_atual())
		if i == 299:
			hash_antes_captura = hash_atual()
			snap = StateSnapshotScript.capture(mm, [ai1, ai2])
	check(not snap.is_empty(), "snapshot do frame 300 capturado")
	check(hash_atual() != "" and hash_antes_captura == hashes[299],
		"capturar nao muda o estado (hash igual antes/depois)")
	var snap_bytes := var_to_bytes(snap)
	check(snap_bytes.size() > 0,
		"snapshot serializavel via var_to_bytes (%d bytes)" % snap_bytes.size())
	var snap_hash: int = hash(snap_bytes)

	for tentativa in 2:
		var fonte: Dictionary = snap if tentativa == 0 \
			else bytes_to_var(snap_bytes)
		check(StateSnapshotScript.restore(mm, fonte, [ai1, ai2]),
			"restauracao %d do frame 300 aceita" % (tentativa + 1))
		check(hash_atual() == hashes[299],
			"restauracao %d: hash imediato = hash do frame 300" % (tentativa + 1))
		var hashes2: Array = []
		for i in range(300, 600):
			if mm.phase == mm.Phase.FIGHTING:
				sim._tick_ai_for(ai1, p1, p2)
				sim._tick_ai_for(ai2, p2, p1)
			else:
				sim._set_override(p1, Vector2.ZERO, "")
				sim._set_override(p2, Vector2.ZERO, "")
			await passo()
			hashes2.append(hash_atual())
		check(hashes2 == hashes.slice(300),
			"restauracao %d: re-simulacao IA viva 300->600 hash identico frame a frame" % (tentativa + 1))
	check(hash(var_to_bytes(snap)) == snap_hash,
		"snapshot nao foi mutado pelas restauracoes/re-simulacoes")

	# ============================================================
	# Intro: snapshot com sequencia pendente do MatchManager
	# ============================================================
	if mm.training_mode:
		mm.set_training_mode(false)
		await sim.wait_frames(2)
	sim._apply_characters(0, 1)
	mm.start_new_match()
	sim._apply_characters(0, 1)
	sim._reset_input_state(p1)
	sim._reset_input_state(p2)
	SimClock.enable_virtual(0)
	await rodar_zerado(20)
	check(mm.phase == mm.Phase.INTRO, "cenario intro: ainda em INTRO no frame 20")
	var snap_intro: Dictionary = StateSnapshotScript.capture(mm)
	var hashes_intro: Array = await rodar_zerado(60)
	check(mm.phase == mm.Phase.FIGHTING, "cenario intro: FIGHTING depois da intro")
	check(StateSnapshotScript.restore(mm, snap_intro),
		"intro: restauracao aceita")
	check(mm.phase == mm.Phase.INTRO, "intro: fase voltou pra INTRO")
	var hashes_intro2: Array = await rodar_zerado(60)
	check(hashes_intro2 == hashes_intro,
		"intro: continuacao identica (contador da sequencia restaurado)")

	# ============================================================
	# Golpe de projétil em recovery + projétil vivo que acerta
	# ============================================================
	await preparar_treino(Vector2(600, 920), Vector2(1100, 920))
	p1.root_fsm.change_state("StandHadoukenLight", {})
	var frames_ate_projetil := 0
	while projeteis_vivos().is_empty() and frames_ate_projetil < 60:
		await rodar_zerado(1)
		frames_ate_projetil += 1
	await rodar_zerado(5)
	var vivos := projeteis_vivos()
	check(vivos.size() == 1, "projetil vivo no momento do snapshot")
	var folha_p1 := String(p1.root_fsm.get_active_leaf().name)
	check(folha_p1 == "StandHadoukenLight",
		"snapshot em meio ao golpe (%s)" % folha_p1)
	var proj_pos: Vector2 = vivos[0].global_position if vivos else Vector2.ZERO
	var snap_proj: Dictionary = StateSnapshotScript.capture(mm)
	var hp2_antes: int = p2.get_component("HealthComponent").current_health
	var hashes_proj: Array = await rodar_zerado(90)
	var hp2_depois: int = p2.get_component("HealthComponent").current_health
	check(hp2_depois < hp2_antes,
		"projetil acertou na continuacao (HP %d -> %d)" % [hp2_antes, hp2_depois])
	check(StateSnapshotScript.restore(mm, snap_proj),
		"projetil: restauracao aceita")
	var vivos2 := projeteis_vivos()
	check(vivos2.size() == 1
		and vivos2[0].global_position == proj_pos
		and vivos2[0].owner_fighter() == p1,
		"projetil recriado na posicao/dono do snapshot")
	check(String(p1.root_fsm.get_active_leaf().name) == "StandHadoukenLight",
		"golpe restaurado na FSM do P1")
	var hashes_proj2: Array = await rodar_zerado(90)
	check(hashes_proj2 == hashes_proj,
		"projetil: continuacao identica (acerto/hitstop/hurt incluidos)")
	check(p2.get_component("HealthComponent").current_health == hp2_depois,
		"projetil: HP final identico apos restauracao")

	# ============================================================
	# Snapshot durante hitstop (golpe corpo a corpo conectado)
	# ============================================================
	await preparar_treino(Vector2(800, 920), Vector2(920, 920))
	p1.root_fsm.change_state("StandLightPunch", {})
	var hitstop_p1 = p1.get_component("HitstopComponent")
	var frames_hitstop := 0
	while hitstop_p1.time_left <= 0.0 and frames_hitstop < 40:
		await rodar_zerado(1)
		frames_hitstop += 1
	check(hitstop_p1.time_left > 0.0,
		"hitstop ativo no momento do snapshot (%.3fs)" % hitstop_p1.time_left)
	var snap_hitstop: Dictionary = StateSnapshotScript.capture(mm)
	var hashes_hitstop: Array = await rodar_zerado(90)
	check(StateSnapshotScript.restore(mm, snap_hitstop),
		"hitstop: restauracao aceita")
	check(hitstop_p1.time_left > 0.0,
		"hitstop restaurado (%.3fs)" % hitstop_p1.time_left)
	var hashes_hitstop2: Array = await rodar_zerado(90)
	check(hashes_hitstop2 == hashes_hitstop,
		"hitstop: continuacao identica (relogio do golpe incluido)")

	# ============================================================
	# Snapshot durante pausa de carga (botao segurado)
	# ============================================================
	await preparar_treino(Vector2(600, 920), Vector2(1700, 920))
	p1.get_component("InputComponent").override_active = true
	p1.get_component("InputComponent").override_held_list = ["punch_light"]
	p1.root_fsm.change_state("StandHadoukenLight", {})
	await rodar_zerado(40, "punch_light", 40)
	var folha_carga = p1.root_fsm.get_active_leaf()
	check(String(folha_carga.name) == "StandHadoukenLight"
		and projeteis_vivos().is_empty(),
		"carga segurada: golpe pausado sem soltar projétil")
	var snap_carga: Dictionary = StateSnapshotScript.capture(mm)
	# Segura mais 20, solta, projétil nasce e voa.
	var hashes_carga: Array = await rodar_zerado(90, "punch_light", 20)
	check(StateSnapshotScript.restore(mm, snap_carga),
		"carga: restauracao aceita")
	check(String(p1.root_fsm.get_active_leaf().name) == "StandHadoukenLight",
		"carga: golpe restaurado ainda pausado")
	var hashes_carga2: Array = await rodar_zerado(90, "punch_light", 20)
	check(hashes_carga2 == hashes_carga,
		"carga: continuacao identica (release/spawn no mesmo tick)")

	# ============================================================
	# Revive do treino: sequencia pendente + KO restaurado
	# ============================================================
	await preparar_treino(Vector2(600, 920), Vector2(1300, 920))
	var hp2 = p2.get_component("HealthComponent")
	hp2.take_damage(hp2.max_health)
	await rodar_zerado(10)
	check(hp2.current_health == 0, "revive: P2 caido aguardando revive")
	var snap_revive: Dictionary = StateSnapshotScript.capture(mm)
	var hashes_revive: Array = await rodar_zerado(90)
	check(hp2.current_health > 0, "revive: P2 reviveu na continuacao")
	check(StateSnapshotScript.restore(mm, snap_revive),
		"revive: restauracao aceita")
	check(hp2.current_health == 0, "revive: HP voltou a zero no snapshot")
	var hashes_revive2: Array = await rodar_zerado(90)
	check(hashes_revive2 == hashes_revive,
		"revive: continuacao identica (contador do revive restaurado)")

	SimClock.disable_virtual()
	print("TESTE SNAPSHOT: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
