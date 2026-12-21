extends SceneTree
# Fase E: throw fecha ciclo, guard/stun quebram, IA decide, treino dummy/reset.
var falhas := 0
var total := 0
func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await physics_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")

	# THROW: setup_hitbox de estado super_throw liga is_throw
	var atk = p1.get_component("AttackComponent")
	var st = p1.find_child("SuperThrowState", true, false)
	if st == null:
		# procura qualquer estado com type_dim super_throw
		for n in p1.find_children("*", "Node", true, false):
			if "type_dim" in n and n.type_dim == "super_throw":
				st = n; break
	check(st != null, "estado super_throw existe")
	if st:
		atk.setup_hitbox(st)
		var hb = p1.get_component("HitboxComponent")
		check(hb.is_throw, "hitbox.is_throw ligado pelo setup_hitbox")
		check(hb.damage == st.damage and hb.damage > 0, "dano do throw na hitbox")

	# GUARD: consome ate quebrar
	var guard = p2.get_component("GuardMeterComponent")
	check(guard != null, "GuardMeterComponent existe")
	var broke := false
	for i in 40:
		guard._last_block_ms = SimClock.now_msec() - 100000
		if guard.consume_from_block("mid"):
			broke = true; break
	check(broke, "guard quebra apos blocks repetidos")
	guard.notify_guard_break_resolved()
	check(guard.guard_bar.current_value >= guard.guard_bar.max_value - 0.01, "guard restaura apos break resolvido")

	# STUN: acumula ate dizzy
	var stun = p2.get_component("StunSystemComponent")
	check(stun != null, "StunSystemComponent existe")
	var dizzy := false
	for i in 60:
		stun._last_hit_ms = SimClock.now_msec() - 100000
		if stun.add_from_hit("high"):
			dizzy = true; break
	check(dizzy, "stun enche e dispara dizzy")
	stun.notify_dizzy_resolved()
	check(stun.stun_bar.current_value <= 0.01, "stun zera apos dizzy resolvido")

	# IA: decide por distancia
	var ai = AIInputComponent.new()
	ai.set_seed(12345) # determinismo: sem seed o teste era flake
	ai.special_chance = 0.0
	var d_far = ai.decide(900.0, -1.0, false)
	check(d_far["direction"].x == -1.0, "IA longe aproxima")
	var d_close = ai.decide(120.0, -1.0, false)
	check(d_close["action"] in ["punch_light", "kick_light"], "IA perto pune com golpe")
	ai.block_chance = 1.0
	var d_block = ai.decide(200.0, -1.0, true)
	check(d_block["direction"].x == 1.0, "IA bloqueia segurando pra tras")
	ai.special_chance = 1.0
	ai.advance_chance = 0.0 # sem dash de avanco preemptando o especial
	ai.ai_retreat_tendency = 1.0 # special_chance efetivo > 1: sempre enfileira
	ai.decide(900.0, -1.0, false)
	check(not ai._motion_queue.is_empty(), "IA longe enfileira motion 236")

	# TREINO: dummy + reset
	mm.set_training_mode(true)
	mm.dummy_mode = 2
	mm._apply_dummy_override()
	var inp2 = p2.get_component("InputComponent")
	check(inp2.override_active and inp2.override_direction.x != 0.0, "dummy bloqueando segura direcao")
	mm.dummy_mode = 1
	mm._apply_dummy_override()
	check(inp2.override_direction == Vector2.ZERO, "dummy parado nao anda")
	p1.global_position = Vector2(200, 500)
	mm.reset_positions()
	check(p1.global_position == mm.p1_spawn_pos, "reset de posicao volta spawn")
	mm.set_training_mode(false)
	check(not inp2.override_active, "sair do treino limpa override")

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE FASE E OK" if falhas == 0 else "TESTE FASE E FALHOU")
	quit(1 if falhas else 0)
