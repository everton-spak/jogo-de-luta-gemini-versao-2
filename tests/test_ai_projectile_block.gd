extends SceneTree
# IA bloqueia projétil de longe: reação com atraso e chance do nível
# (Fácil 42f/0.3, Normal 18f/0.6, Difícil 8f/0.85), decisão travada por
# projétil e retomada depois que a ameaça some. Sem cena: decide/tick
# puros + o scanner de projéteis com nós soltos fora da árvore.
# godot --headless --path . --script res://tests/test_ai_projectile_block.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

# Frames até a IA segurar pra trás (facing=-1, trás = +1) com projétil
# vindo a 700px e oponente longe; -1 se nunca bloquear em 120 frames.
func frames_ate_bloquear(ai: AIInputComponent) -> int:
	for i in 120:
		var d: Dictionary = ai.tick(900.0, -1.0, false, 700.0)
		if d["direction"].x == 1.0:
			return i + 1
	return -1

func _init() -> void:
	# --- decide(): projétil no alcance vira block, fora não ---
	var ai = AIInputComponent.new()
	ai.set_seed(12345) # determinismo: sem seed o teste era flake
	ai.apply_level(2)
	ai.block_chance = 1.0
	ai.jump_over_chance = 0.0 # isola o block (pulo tem teste proprio)
	ai.special_chance = 0.0
	var d_proj = ai.decide(900.0, -1.0, false, 700.0)
	check(d_proj["direction"].x == 1.0, "decide bloqueia projetil a 700px")
	var d_fora = ai.decide(900.0, -1.0, false, 900.0)
	check(d_fora["direction"].x == -1.0, "decide ignora projetil fora do alcance e aproxima")
	var d_sem = ai.decide(900.0, -1.0, false)
	check(d_sem["direction"].x == -1.0, "decide sem projetil aproxima como antes")

	# --- tick(): atraso de reação por nível (chance forçada a 1) ---
	var ai_hard = AIInputComponent.new()
	ai_hard.set_seed(12345) # determinismo: sem seed o teste era flake
	ai_hard.apply_level(2)
	ai_hard.block_chance = 1.0
	ai_hard.jump_over_chance = 0.0
	ai_hard.special_chance = 0.0
	var f_hard := frames_ate_bloquear(ai_hard)
	check(f_hard > 0 and f_hard <= 10,
		"IA Dificil bloqueia projetil de longe rapido (%d frames)" % f_hard)

	var ai_normal = AIInputComponent.new()
	ai_normal.set_seed(12345) # determinismo: sem seed o teste era flake
	ai_normal.apply_level(1)
	ai_normal.block_chance = 1.0
	ai_normal.jump_over_chance = 0.0
	ai_normal.special_chance = 0.0
	var f_normal := frames_ate_bloquear(ai_normal)
	check(f_normal > f_hard and f_normal <= 20,
		"IA Normal reage mais devagar que a Dificil (%d frames)" % f_normal)

	var ai_easy = AIInputComponent.new()
	ai_easy.set_seed(12345) # determinismo: sem seed o teste era flake
	ai_easy.apply_level(0)
	ai_easy.block_chance = 1.0
	ai_easy.jump_over_chance = 0.0
	ai_easy.special_chance = 0.0
	var f_easy := frames_ate_bloquear(ai_easy)
	check(f_easy > f_normal,
		"IA Facil reage mais devagar que a Normal (%d frames)" % f_easy)

	# --- Chance zero: não bloqueia, continua aproximando ---
	var ai_sem_chance = AIInputComponent.new()
	ai_sem_chance.set_seed(12345) # determinismo: sem seed o teste era flake
	ai_sem_chance.apply_level(2)
	ai_sem_chance.block_chance = 0.0
	ai_sem_chance.special_chance = 0.0
	check(frames_ate_bloquear(ai_sem_chance) == -1,
		"IA com block_chance 0 nao bloqueia projetil")

	# --- Segura o block enquanto a ameaça dura e retoma depois ---
	var ai_segura = AIInputComponent.new()
	ai_segura.set_seed(12345) # determinismo: sem seed o teste era flake
	ai_segura.apply_level(2)
	ai_segura.block_chance = 1.0
	ai_segura.jump_over_chance = 0.0
	ai_segura.special_chance = 0.0
	frames_ate_bloquear(ai_segura)
	var segurou := true
	for i in 30:
		var d: Dictionary = ai_segura.tick(900.0, -1.0, false, 300.0)
		if d["direction"].x != 1.0:
			segurou = false
	check(segurou, "IA segura o block enquanto o projetil vem")
	var retomou := false
	for i in 30:
		var d: Dictionary = ai_segura.tick(900.0, -1.0, false, INF)
		if d["direction"].x == -1.0:
			retomou = true
			break
	check(retomou, "IA retoma a aproximacao quando a ameaca some")

	# --- Scanner: só projétil ativo do oponente vindo na direção ---
	var pai := Node2D.new()
	var lutador := Fighter.new()
	lutador.position = Vector2(1000, 920)
	pai.add_child(lutador)
	check(AIInputComponent.incoming_projectile_distance(lutador) == INF,
		"scanner sem projetil retorna INF")

	var proj := HadoukenProjectile.new()
	proj.position = Vector2(400, 826)
	proj._active = true
	proj._direction = 1.0
	proj._speed = 520.0
	pai.add_child(proj)
	check(AIInputComponent.incoming_projectile_distance(lutador) == 600.0,
		"scanner mede projetil vindo a 600px")

	proj._direction = -1.0
	check(AIInputComponent.incoming_projectile_distance(lutador) == INF,
		"scanner ignora projetil indo embora")
	proj._direction = 1.0

	var hitbox := HitboxComponent.new()
	hitbox.fighter = lutador
	proj._hitbox = hitbox
	check(AIInputComponent.incoming_projectile_distance(lutador) == INF,
		"scanner ignora o proprio projetil")
	proj._hitbox = null

	proj._active = false
	check(AIInputComponent.incoming_projectile_distance(lutador) == INF,
		"scanner ignora projetil inativo")
	pai.free()
	hitbox.free()

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE AI PROJECTILE BLOCK OK" if falhas == 0 else "TESTE AI PROJECTILE BLOCK FALHOU")
	quit(1 if falhas else 0)
