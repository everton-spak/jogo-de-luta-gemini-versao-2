extends SceneTree
# Determinismo etapa 2 (2026-12-21): frame data real nos .tres.
# A duracao de cada golpe e a contagem startup+active+recovery medida
# da animacao quando ela era o relogio (total = ticks da animacao + 1,
# fixed-fps 60); a animacao virou so exibicao. Trava:
# - todo golpe folha com active+recovery > 0 e total medido (excecoes:
#   .tres de FSM pai zerados; shoryuken/flash com total nominal, fim
#   pela fisica; joudan com relogio sem o freeze de viagem);
# - golpe encerra pela contagem mesmo com sprite pausado/forçado;
# - carga congela a contagem (nao encerra segurando) e o release
#   reproduz o timing antigo tick a tick;
# - projetil nasce no spawn_tick do .tres;
# - variante close/far com duracoes proprias;
# - hitstop: no tick em que expira o sprite avanca com a FSM ainda
#   congelada, entao o relogio ganha 1 tick por episodio (era o
#   comportamento da animacao como relogio).
# Rode: godot --headless --path . --script res://tests/test_frame_data_real.gd
const Validator := preload("res://tools/validate_cancel.gd")

var falhas := 0
var total := 0
var p1
var p2
var inp
var prox
var hitbox

# total medido (startup+active+recovery) por .tres de golpe folha
const TOTAIS := {
	"stand_light_punch": 31, "stand_light_kick": 43,
	"stand_heavy_punch": 38, "stand_heavy_kick": 62,
	"crouch_light_punch": 25, "crouch_light_kick": 31,
	"crouch_heavy_punch": 38, "crouch_heavy_kick": 55,
	"air_light_punch": 43, "air_light_kick": 62,
	"air_heavy_punch": 49, "air_heavy_kick": 49,
	"air_divekick_light": 19, "air_divekick_heavy": 19,
	"stand_tatsumaki_light": 43, "stand_tatsumaki_heavy": 43,
	"crouch_tatsumaki_light": 43, "crouch_tatsumaki_heavy": 43,
	"air_tatsumaki_light": 43, "air_tatsumaki_heavy": 43,
	"stand_joudan_light": 53, "stand_joudan_heavy": 53,
	"normal_throw": 31,
	"shoryuken_light": 48, "shoryuken_heavy": 58,
	"zoner_flash_light": 48, "zoner_flash_heavy": 58,
	"stand_hadouken_light": 59, "stand_hadouken_heavy": 65,
	"crouch_hadouken_light": 55, "crouch_hadouken_heavy": 55,
	"air_hadouken_light": 49, "air_hadouken_heavy": 49,
	"zoner_blast_light": 59, "zoner_blast_heavy": 65,
	# Overrides do Balanced (deslocamentos Ryu): mesmos totais.
	"balanced_stand_heavy_punch": 38, "balanced_air_light_punch": 43,
	"balanced_air_heavy_punch": 49, "balanced_air_light_kick": 62,
	"balanced_crouch_light_kick": 31, "balanced_crouch_heavy_kick": 55,
	"balanced_stand_light_punch": 31, "balanced_stand_light_kick": 43,
	"balanced_stand_heavy_kick": 62,
	"balanced_crouch_light_punch": 25, "balanced_crouch_heavy_punch": 38,
	"balanced_air_heavy_kick": 49,
	"balanced_shoryuken_light": 48, "balanced_shoryuken_heavy": 58,
	"balanced_stand_tatsumaki_light": 43, "balanced_stand_tatsumaki_heavy": 43,
	"balanced_crouch_tatsumaki_light": 43, "balanced_crouch_tatsumaki_heavy": 43,
	"balanced_air_tatsumaki_light": 43, "balanced_air_tatsumaki_heavy": 43,
	"balanced_stand_joudan_light": 53, "balanced_stand_joudan_heavy": 53,
	"balanced_air_divekick_light": 19, "balanced_air_divekick_heavy": 19,
	"balanced_normal_throw": 31,
}
const TOTAIS_CLOSE := {
	"stand_light_punch": 36, "stand_light_kick": 43,
	"stand_heavy_punch": 37, "stand_heavy_kick": 43,
	"balanced_stand_heavy_punch": 37, "balanced_stand_light_punch": 36,
	"balanced_stand_light_kick": 43, "balanced_stand_heavy_kick": 43,
}
const PAIS := ["stand_attack", "crouch_attack", "air_attack",
	"shoryuken_f_s_m"]

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func esperar(n: int) -> void:
	for i in n:
		await physics_frame

func folha() -> String:
	var leaf = p1.root_fsm.get_active_leaf()
	return String(leaf.name) if leaf else "?"

func preparar() -> void:
	inp.override_active = true
	inp.override_held_list = []
	inp.override_just_pressed_list = []
	p1.velocity = Vector2.ZERO
	p1.global_position = Vector2(600, 920)
	p2.global_position = Vector2(1700, 920)
	p2.velocity = Vector2.ZERO
	p1.root_fsm.change_state("IdleState", {})
	await esperar(4)
	p1.velocity = Vector2.ZERO
	p1.global_position = Vector2(600, 920)

# Executa o golpe (sem acertar) e retorna ticks ate sair, hit_on e spawn.
# hold_until: ultimo tick com o botao de carga segurado (0 = nao segura).
# sabotar_sprite: pausa e congela o sprite no tick 5 (animacao nao e
# mais relogio, a duracao nao pode mudar).
func medir(estado: String, near := false, btn := "", hold_until := 0,
		sabotar_sprite := false, hitstop_at := 0) -> Dictionary:
	await preparar()
	prox.is_target_near = near
	var leaf = p1.find_child(estado, true, false)
	var sprite = p1.get_node("AnimatedSprite2D")
	if hold_until > 0:
		inp.override_held_list = [btn]
	p1.root_fsm.change_state(estado, {})
	var hit_on := -1
	var spawn := -1
	var ticks := 0
	for f in 400:
		inp.override_held_list = [btn] if ticks + 1 <= hold_until else []
		await physics_frame
		ticks += 1
		if sabotar_sprite and ticks == 5:
			sprite.pause()
			sprite.frame = 0
		if hitstop_at > 0 and ticks == hitstop_at:
			p1.get_component("HitstopComponent").start_hitstop(0.1)
		if leaf.get("_spawned") == true and spawn < 0:
			spawn = ticks
		if hitbox.is_active() and hit_on < 0:
			hit_on = ticks
		if folha() != estado:
			break
	inp.override_held_list = []
	return {"ticks": ticks, "hit_on": hit_on, "spawn": spawn,
		"saiu": folha()}

func _init() -> void:
	# --- Dados: todos os .tres ---
	var dir := DirAccess.open("res://data/moves")
	var nomes: Array = []
	for nome in dir.get_files():
		if nome.ends_with(".tres"):
			nomes.append(nome.trim_suffix(".tres"))
	nomes.sort()
	var esperado: Array = TOTAIS.keys() + PAIS
	esperado.sort()
	check(nomes == esperado, "inventario de .tres confere (%d arquivos)" % nomes.size())
	var dados_ok := true
	for nome in TOTAIS:
		var md = load("res://data/moves/%s.tres" % nome)
		var tot: int = md.startup_frames + md.active_frames + md.recovery_frames
		if md.startup_frames != 3 or md.active_frames + md.recovery_frames <= 0 \
				or tot != int(TOTAIS[nome]):
			dados_ok = false
			print("  dado divergente: ", nome, " total=", tot)
		if TOTAIS_CLOSE.has(nome):
			var tot_close: int = md.startup_frames + md.active_frames_close \
				+ md.recovery_frames_close
			if md.anim_close == "" or tot_close != int(TOTAIS_CLOSE[nome]):
				dados_ok = false
				print("  close divergente: ", nome, " total=", tot_close)
		if md.charge_pause_frame >= 0 and md.charge_pause_tick <= 0:
			dados_ok = false
			print("  charge_pause_tick ausente: ", nome)
		if "hadouken" in nome or "blast" in nome:
			if md.spawn_tick != 31:
				dados_ok = false
				print("  spawn_tick divergente: ", nome, " ", md.spawn_tick)
	check(dados_ok, "frame data real em todos os golpes folha (totais medidos)")
	var pais_ok := true
	for nome in PAIS:
		var md = load("res://data/moves/%s.tres" % nome)
		if md.active_frames + md.recovery_frames != 0 or md.animation_name != "":
			pais_ok = false
	check(pais_ok, "excecao documentada: .tres de FSM pai zerados, sem animacao")
	var blast_l = load("res://data/moves/zoner_blast_light.tres")
	var blast_h = load("res://data/moves/zoner_blast_heavy.tres")
	check(blast_l.recovery_frames == 16 and blast_h.recovery_frames == 22,
		"recovery_time virou recovery_frames (0.26s=16f, 0.36s=22f)")

	# --- Validador: frame data zerado e erro ---
	var config := {
		"cancel_lists_by_result": {"whiff": ["tier"], "block": ["tier"],
			"hit": ["tier"], "neutral": ["tier"]},
		"enable_gatling": true, "require_hit_to_special_cancel": false,
		"block_reused_moves_in_sequence": true,
		"allow_cancel_in_startup": true, "allow_cancel_in_active": true,
		"allow_cancel_in_recovery": true,
		"gatling": {"light": ["light"], "heavy": []},
	}
	var sem_dado := [{"name": "Jab", "tier": 1, "strength": "light",
		"can_cancel_self": false, "startup_frames": 3,
		"active_frames": 0, "recovery_frames": 0}]
	var r := Validator.validate_data(config, sem_dado)
	check(not r["errors"].is_empty()
		and String(r["errors"][0]).contains("sem frame data"),
		"validador aponta golpe folha sem frame data real")

	# --- Cena ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await esperar(12)
	p1 = cena.get_node("Player1")
	p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	mm.set_training_mode(true)
	await esperar(3)
	p1.apply_character(load("res://data/characters/balanced.tres"))
	inp = p1.get_component("InputComponent")
	prox = p1.get_component("ProximityBoxComponent")
	hitbox = p1.get_component("HitboxComponent")

	var hybrid = p1.find_child("HybridDashState", true, false)
	var super_throw = p1.find_child("SuperThrowState", true, false)
	check(hybrid.active_frames == 16 and super_throw.active_frames == 28,
		"hybrid dash/super throw (sem .tres) com active real no _init")

	var lp_far: Dictionary = await medir("StandLightPunch")
	check(lp_far["ticks"] == 31 and lp_far["hit_on"] == 3,
		"LP far encerra no tick 31, hitbox no 3 (veio %d/%d)"
		% [lp_far["ticks"], lp_far["hit_on"]])
	var lp_sabotado: Dictionary = await medir("StandLightPunch", false, "", 0, true)
	check(lp_sabotado["ticks"] == 31,
		"LP far com sprite pausado/forçado encerra igual (31, veio %d)"
		% lp_sabotado["ticks"])
	var lp_close: Dictionary = await medir("StandLightPunch", true)
	check(lp_close["ticks"] == 36, "LP close dura 36f (veio %d)" % lp_close["ticks"])
	var hk_far: Dictionary = await medir("StandHeavyKick")
	var hk_close: Dictionary = await medir("StandHeavyKick", true)
	check(hk_far["ticks"] == 62 and hk_close["ticks"] == 43,
		"HK far 62f / close 43f (veio %d/%d)" % [hk_far["ticks"], hk_close["ticks"]])

	# Hitstop de 0,1s no tick 3 congela a FSM por 7 ticks, mas o
	# relogio ganha 1 tick no fim do hitstop: 31 + 7 - 1 = 37 de
	# parede (sem o ganho seriam 38; era assim com a animacao).
	var clk_hitstop: Dictionary = await medir("CrouchLightKick", false,
		"", 0, false, 3)
	check(clk_hitstop["ticks"] == 37,
		"crouch LK com hitstop encerra no tick 37 de parede (veio %d)"
		% clk_hitstop["ticks"])
	# Hitstop comecando no tick em que a animacao ja acabou (HP close
	# de 37f, hitstop no tick 36): o play() do fim do hitstop
	# reiniciava a animacao e o golpe durava outra animacao inteira.
	var hp_restart: Dictionary = await medir("StandHeavyPunch", true,
		"", 0, false, 36)
	check(hp_restart["ticks"] == 79,
		"HP close com hitstop no fim reinicia o relogio (79, veio %d)"
		% hp_restart["ticks"])

	var had: Dictionary = await medir("StandHadoukenLight")
	check(had["spawn"] == 31 and had["ticks"] == 59,
		"hadouken leve spawna no tick 31 e encerra no 59 (veio %d/%d)"
		% [had["spawn"], had["ticks"]])
	var had_sabotado: Dictionary = await medir("StandHadoukenLight", false, "", 0, true)
	check(had_sabotado["spawn"] == 31 and had_sabotado["ticks"] == 59,
		"hadouken com sprite pausado spawna/encerra igual (31/59)")

	# Carga: segurar nao encerra; release reproduz o timing antigo.
	var tatsu_carga: Dictionary = await medir("StandTatsumakiLight", false,
		"kick_light", 40)
	check(tatsu_carga["ticks"] == 77 and tatsu_carga["hit_on"] == 43,
		"tatsumaki segurando 40f: hitbox no 43, fim no 77 (veio %d/%d)"
		% [tatsu_carga["hit_on"], tatsu_carga["ticks"]])
	var tatsu_1tick: Dictionary = await medir("StandTatsumakiLight", false,
		"kick_light", 1)
	check(tatsu_1tick["ticks"] == 43 and tatsu_1tick["hit_on"] == 4,
		"tatsumaki segurando 1 tick: launch atrasa, fim nao (4/43)")
	var had_carga: Dictionary = await medir("StandHadoukenLight", false,
		"punch_light", 40)
	check(had_carga["spawn"] == 59 and had_carga["ticks"] == 87,
		"hadouken segurando 40f: spawn no 59, fim no 87 (veio %d/%d)"
		% [had_carga["spawn"], had_carga["ticks"]])

	# Joudan: relogio de 53f sem o freeze de viagem (parede 58f).
	var joudan: Dictionary = await medir("StandJoudanLight")
	var atk = p1.get_component("AttackComponent")
	check(joudan["ticks"] == 58 and int(atk.get("_clock")) == 53,
		"joudan leve: 58f de parede, relogio de 53f (veio %d/%d)"
		% [joudan["ticks"], int(atk.get("_clock"))])

	# Shoryuken: excecao pela fisica, sprite nao encerra.
	var shoryu: Dictionary = await medir("ShoryukenLight", false, "", 0, true)
	check(shoryu["ticks"] == 48 and shoryu["saiu"] == "FallState",
		"shoryuken leve encerra no 48 pela fisica mesmo com sprite pausado (veio %d)"
		% shoryu["ticks"])

	# Zoner: blast pelo override, mesmo timing do hadouken leve.
	p1.apply_character(load("res://data/characters/zoner.tres"))
	var blast: Dictionary = await medir("StandHadoukenLight")
	check(blast["spawn"] == 31 and blast["ticks"] == 59,
		"blast leve do Zoner spawna no 31 e encerra no 59")
	var flash: Dictionary = await medir("ShoryukenLight")
	check(flash["ticks"] == 48, "flash leve do Zoner encerra no 48 (fisica)")

	print("TESTE FRAME DATA REAL: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
