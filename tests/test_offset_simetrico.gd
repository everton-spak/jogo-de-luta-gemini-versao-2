extends SceneTree
# Offset simetrico das posturas (correcao aprovada em 2026-12-17):
# stand/crouch/air com x=0 no PostureComponent e nas shapes, pra
# hurtbox/corpo nao favorecerem quem luta pra direita. Antes o
# offset fixo de -3.9px dava +8px de alcance lutando pra direita
# (LP 158px x 150px) e 70% pro P1 no mirror Balanced.
# godot --headless --path . --script res://tests/test_offset_simetrico.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func hp(f) -> int:
	return f.get_component("HealthComponent").current_health

func esperar(frames: int) -> void:
	for i in frames:
		await physics_frame

var p1
var p2
var mm

func preparar(ataque_a_direita: bool, distancia: float) -> void:
	for f in [p1, p2]:
		var h = f.get_component("HealthComponent")
		h.heal(h.max_health)
		f.velocity = Vector2.ZERO
		f.root_fsm.change_state("IdleState", {})
	if ataque_a_direita:
		p1.global_position = Vector2(900, 920)
		p2.global_position = Vector2(900 + distancia, 920)
	else:
		p1.global_position = Vector2(900 + distancia, 920)
		p2.global_position = Vector2(900, 920)
	p1.velocity = Vector2.ZERO
	p2.velocity = Vector2.ZERO

# Maior distancia (origem a origem) em que o golpe conecta, por busca
# binaria entre 100 e 220px. Atacante e sempre o P1; muda so o lado.
func alcance_maximo(estado: String, ataque_a_direita: bool) -> float:
	var lo := 100.0
	var hi := 220.0
	while hi - lo > 1.0:
		var meio := (lo + hi) / 2.0
		preparar(ataque_a_direita, meio)
		await esperar(4)
		p1.root_fsm.change_state(estado, {})
		await esperar(50)
		if hp(p2) < 1000:
			lo = meio
		else:
			hi = meio
	return lo

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await esperar(12)
	p1 = cena.get_node("Player1")
	p2 = cena.get_node("Opponent")
	mm = cena.get_node("MatchManager")
	mm.set_training_mode(true)
	await esperar(3)
	var balanced = load("res://data/characters/balanced.tres")
	p1.apply_character(balanced)
	p2.apply_character(balanced)

	# --- Posturas e shapes com x=0 nos dois lutadores ---
	for f in [p1, p2]:
		var post = f.get_component("PostureComponent")
		check(post.stand_pos.x == 0.0 and post.crouch_pos.x == 0.0 and post.air_pos.x == 0.0,
			"posturas stand/crouch/air com x=0 (%s)" % f.name)
	# Aplica as tres posturas e confere collider/hurtbox/throw hurtbox.
	var post1 = p1.get_component("PostureComponent")
	for postura in ["stand", "crouch", "air"]:
		post1.apply(postura)
		var xs_ok: bool = p1.get_node("CollisionShape2D").position.x == 0.0 \
			and p1.get_node("HurtboxArea/CollisionShape2D").position.x == 0.0 \
			and p1.get_node("ThrowHurtboxArea/CollisionShape2D").position.x == 0.0
		check(xs_ok, "collider/hurtbox/throw hurtbox com x=0 na postura %s" % postura)
	post1.apply("stand")

	# --- Reset de round nao reaplica offset ---
	mm.reset_positions()
	await esperar(5)
	check(p1.get_node("HurtboxArea/CollisionShape2D").position.x == 0.0 \
		and p2.get_node("HurtboxArea/CollisionShape2D").position.x == 0.0 \
		and p1.get_node("CollisionShape2D").position.x == 0.0 \
		and p2.get_node("CollisionShape2D").position.x == 0.0,
		"apos reset de posicoes, hurtbox/corpo seguem com x=0")

	# --- Alcance espelhado igual: LP, HP e throw ---
	for estado in ["StandLightPunch", "StandHeavyPunch", "NormalThrowState"]:
		var dir: float = await alcance_maximo(estado, true)
		var esq: float = await alcance_maximo(estado, false)
		check(absf(dir - esq) <= 1.0,
			"alcance espelhado %s: %.0fpx pra direita x %.0fpx pra esquerda" % [estado, dir, esq])

	# --- Trade simultaneo continua igual (955 x 955) ---
	preparar(true, 110.0)
	await esperar(4)
	p1.root_fsm.change_state("StandLightPunch", {})
	p2.root_fsm.change_state("StandLightPunch", {})
	await esperar(60)
	check(hp(p1) == 955 and hp(p2) == 955,
		"trade LP simultaneo segue 955x955 (P1 %d, P2 %d)" % [hp(p1), hp(p2)])

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE OFFSET SIMETRICO OK" if falhas == 0 else "TESTE OFFSET SIMETRICO FALHOU")
	quit(1 if falhas else 0)
