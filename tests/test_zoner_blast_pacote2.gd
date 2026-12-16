extends SceneTree
# Pacote 2 de ajuste do Zoner (aprovado pelo Everton em 2026-12-16):
# blast leve dano 70 -> 65 (abaixo do limite de 70 que gera chip no
# block em HurtboxComponent, entao bloquear o leve nao custa vida) e
# recovery 0.18s -> 0.22s. Pesado, velocidade, counter e triangulo
# intactos. Trava os valores nos .tres e o comportamento na cena:
# leve bloqueado nao tira HP; pesado bloqueado continua dando chip.
# godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_blast_pacote2.gd

var falhas := 0
var total := 0
var strikes := 0
var strikes_bloqueando := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _on_strike(_attacker: Node, is_blocking: bool, _hitstun: float,
		_target_type: String) -> void:
	strikes += 1
	if is_blocking:
		strikes_bloqueando += 1

func _set_override(fighter, direction: Vector2) -> void:
	var inp = fighter.get_component("InputComponent")
	if not inp:
		return
	inp.override_active = true
	inp.override_direction = direction
	inp.override_held = ""
	inp.override_just_pressed_list = []
	inp.override_held_list.clear()
	inp.override_just_released_list.clear()

# Avanca n frames segurando tras no P1 (block) e neutro no P2.
func _frames_bloqueando(p1, p2, n: int) -> void:
	for i in n:
		_set_override(p1, Vector2(-1, 0))
		_set_override(p2, Vector2.ZERO)
		await physics_frame
		SimClock.advance(1.0 / 60.0)

func _hp(fighter) -> int:
	var hp = fighter.get_component("HealthComponent")
	return int(hp.current_health) if hp else -1

# Dispara o blast do estado dado a partir do P2 e espera o contato
# no P1 bloqueando; retorna o HP do P1 depois do contato.
func _blast_bloqueado(p1, p2, estado) -> int:
	var spawner = p2.get_component("ProjectileSpawnerComponent")
	spawner.call("spawn_and_launch",
		estado.projectile_scene,
		estado.spawn_marker_name,
		estado.spawn_marker_alt,
		estado.spawn_offset_fallback,
		estado.proj_speed, estado.proj_speed_y,
		estado.proj_damage, estado.proj_hitstun,
		estado.proj_knockback, 1.0, String(estado.name))
	var antes := strikes
	for i in 240:
		await _frames_bloqueando(p1, p2, 1)
		if strikes > antes:
			break
	# Deixa o blockstun assentar antes de ler o HP.
	await _frames_bloqueando(p1, p2, 30)
	return _hp(p1)

func _init() -> void:
	# --- Valores travados nos .tres ---
	var leve = load("res://data/moves/zoner_blast_light.tres")
	var pesado = load("res://data/moves/zoner_blast_heavy.tres")
	check(leve != null and leve.proj_damage == 65,
		"blast leve dano 65 (pacote 2, abaixo do limite de chip)")
	check(leve != null and absf(leve.recovery_time - 0.26) < 0.001,
		"blast leve recovery 0.26s (pacote 2 levou a 0.22, pacote 1 a 0.26)")
	check(leve != null and leve.proj_speed == 480.0,
		"blast leve velocidade 480 (pacote 1)")
	check(pesado != null and pesado.proj_damage == 100
		and absf(pesado.recovery_time - 0.36) < 0.001,
		"blast pesado dano 100 intacto, recovery 0.36s (pacote 1)")

	# --- Cena: P1 balanced bloqueando, P2 zoner dispara ---
	SimClock.enable_virtual(0)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
		SimClock.advance(1.0 / 60.0)
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	var hurtbox = p1.get_component("HurtboxComponent")
	hurtbox.strike_received.connect(_on_strike)
	mm.confirm_selection()
	for i in 600:
		if mm.phase == mm.Phase.FIGHTING:
			break
		await _frames_bloqueando(p1, p2, 1)
	check(mm.phase == mm.Phase.FIGHTING, "partida entra em FIGHTING")
	await _frames_bloqueando(p1, p2, 30)

	var hp_antes := _hp(p1)
	var estado_leve = p2.find_child("StandHadoukenLight", true, false)
	var hp_depois_leve := await _blast_bloqueado(p1, p2, estado_leve)
	check(strikes_bloqueando >= 1, "blast leve foi bloqueado (strike em block)")
	check(hp_depois_leve == hp_antes,
		"blast leve bloqueado nao da chip (HP %d -> %d)" % [hp_antes, hp_depois_leve])

	# Controle: o pesado continua dando chip no block.
	var hp_antes_pesado := _hp(p1)
	var estado_pesado = p2.find_child("StandHadoukenHeavy", true, false)
	check(estado_pesado != null, "estado do blast pesado existe")
	if estado_pesado:
		var hp_depois_pesado := await _blast_bloqueado(p1, p2, estado_pesado)
		check(hp_depois_pesado < hp_antes_pesado,
			"blast pesado bloqueado continua dando chip (HP %d -> %d)"
			% [hp_antes_pesado, hp_depois_pesado])

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE ZONER BLAST PACOTE2 OK" if falhas == 0 else "TESTE ZONER BLAST PACOTE2 FALHOU")
	quit(1 if falhas else 0)
