extends SceneTree
# Fase F (blueprint FightingChampion): CharacterData + triangulo de
# arquetipos, Zoner de charge (blast/flash), selecao de personagem,
# dificuldade de IA em niveis, counter-hit do Zoner.
var falhas := 0
var total := 0
func _add_aged(buf, action: String) -> void:
	buf.history._add_to_buffer(action)
	buf.history._buffer[-1]["timestamp"] = SimClock.now_msec() - 100

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- CharacterData / triangulo (puro, sem cena) ---
	var balanced = load("res://data/characters/balanced.tres")
	var zoner = load("res://data/characters/zoner.tres")
	check(balanced != null and zoner != null, "CharacterData balanced/zoner carregam")
	check(absf(balanced.mix_sum() - 1.0) < 0.001, "mistura balanced soma 1.0")
	check(absf(zoner.mix_sum() - 1.0) < 0.001, "mistura zoner soma 1.0")
	check(balanced.damage_multiplier_vs(balanced) == 1.0, "espelho balanced = 1.0 (numeros intactos)")
	check(zoner.damage_multiplier_vs(zoner) == 1.0, "espelho zoner = 1.0")
	# Zoner (0.7) vence Rushdown; balanced e 0.5 rushdown -> zoner em vantagem.
	check(zoner.damage_multiplier_vs(balanced) > 1.0, "zoner tem vantagem no triangulo vs balanced")
	check(balanced.damage_multiplier_vs(zoner) < 1.0, "balanced em desvantagem vs zoner")
	check(zoner.counter_hit_multiplier == 1.25, "counter-hit do zoner = 1.25 (pacote 3)")
	check(balanced.counter_hit_multiplier == 1.0, "balanced sem counter-hit especial")

	# --- Cena: selecao abre, P1 balanced vs P2 zoner por padrao ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")
	check(mm.phase == mm.Phase.SELECT, "abre na selecao de personagem")
	check(p1.character_id == "balanced" and p2.character_id == "zoner", "padrao P1 balanced vs P2 zoner")
	var blast_state = p2.find_child("StandHadoukenLight", true, false)
	check(blast_state != null and blast_state.proj_damage == 65, "zoner usa zoner_blast_light.tres (proj 65, pacote 2)")
	var flash_state = p2.find_child("ShoryukenLight", true, false)
	check(flash_state != null and flash_state.damage == 95, "zoner usa zoner_flash_light.tres (dano 95)")
	var p1_hadouken = p1.find_child("StandHadoukenLight", true, false)
	check(p1_hadouken != null and p1_hadouken.proj_damage == 75, "balanced mantem hadouken original (proj 75)")

	# Trocar selecao: P1 vira zoner, P2 vira balanced, dados restauram.
	mm.select_character(1)
	check(p1.character_id == "zoner" and p2.character_id == "balanced", "selecao troca os personagens")
	check(p1.find_child("StandHadoukenLight", true, false).proj_damage == 65, "P1 zoner ganha blast (proj 65)")
	check(p2.find_child("StandHadoukenLight", true, false).proj_damage == 75, "P2 balanced restaura hadouken original")
	mm.select_character(0)
	check(p1.character_id == "balanced" and p2.character_id == "zoner", "selecao volta ao padrao")

	# --- Charge do Zoner (P2) e gate de personagem ---
	var tags: Array[String] = ["Cancellable", "Grounded", "Neutral"]
	var buf2 = p2.get_component("InputBufferComponent")
	var inp2 = p2.get_component("InputComponent")
	# Blast: carga B pronta + Frente + soco leve.
	buf2.charge._dir_charge_time["B"] = 700.0
	inp2.override_active = true
	inp2.override_direction = Vector2(-1, 0) # P2 olha pra esquerda: frente = -x
	_add_aged(buf2, "punch_light")
	var r_blast = buf2.check_special_moves(tags)
	check(r_blast.get("query", {}).get("type", "") == "hadouken", "charge B->F+soco gera blast do zoner")
	# Sem carga, nao sai.
	buf2.charge._dir_charge_time["B"] = 0.0
	buf2.history._add_to_buffer("punch_light")
	var r_sem_carga = buf2.check_special_moves(tags)
	check(r_sem_carga.get("query", {}).get("type", "") != "hadouken", "sem carga o blast nao sai")
	# Flash: carga D pronta + Cima + chute leve (vence o pulo).
	buf2.charge._dir_charge_time["D"] = 700.0
	inp2.override_direction = Vector2(0, -1)
	_add_aged(buf2, "kick_light")
	var r_flash = buf2.check_special_moves(tags)
	check(r_flash.get("query", {}).get("type", "") == "shoryuken", "charge D->U+chute gera flash do zoner")
	inp2.override_active = false
	inp2.override_direction = Vector2.ZERO

	# Balanced nao tem charge; zoner nao tem motion 236.
	var buf1 = p1.get_component("InputBufferComponent")
	buf1.charge._dir_charge_time["B"] = 700.0
	var inp1 = p1.get_component("InputComponent")
	inp1.override_active = true
	inp1.override_direction = Vector2(1, 0)
	buf1.history._add_to_buffer("punch_light")
	var r_bal_charge = buf1.check_special_moves(tags)
	check(r_bal_charge.get("query", {}).get("type", "") != "hadouken", "balanced nao dispara blast de charge")
	inp1.override_active = false
	inp1.override_direction = Vector2.ZERO
	buf2.history._buffer.clear()
	for entry in ["D", "DF", "F", "punch_light"]:
		buf2.history._add_to_buffer(entry)
	var r_zoner_motion = buf2.check_special_moves(tags)
	check(r_zoner_motion.get("query", {}).get("type", "") != "hadouken", "zoner nao dispara hadouken de motion 236")

	# HK+HP continua meter_charge mesmo pro zoner com carga pronta.
	buf2.history._buffer.clear()
	buf2.charge._dir_charge_time["B"] = 700.0
	inp2.override_active = true
	inp2.override_direction = Vector2(-1, 0)
	buf2.history._add_to_buffer("kick_heavy")
	buf2.history._add_to_buffer("punch_heavy")
	var r_meter = buf2.check_special_moves(tags)
	check(r_meter.get("query", {}).get("type", "") == "meter_charge", "HK+HP do zoner continua meter_charge")
	inp2.override_active = false
	inp2.override_direction = Vector2.ZERO

	# --- Confirmar selecao comeca a luta ---
	mm.confirm_selection()
	check(mm.phase == mm.Phase.INTRO or mm.phase == mm.Phase.FIGHTING, "confirmar selecao comeca a partida")

	# --- Dificuldade da IA ---
	var ai = AIInputComponent.new()
	ai.set_seed(12345) # determinismo: sem seed o teste era flake
	ai.apply_level(1)
	check(ai.decision_interval_frames == 18 and ai.block_chance == 0.6 and ai.aggression == 1.0, "IA Normal = numeros de antes")
	ai.apply_level(0)
	var facil_interval: int = ai.decision_interval_frames
	ai.apply_level(2)
	check(facil_interval > 18 and ai.decision_interval_frames < 18, "IA Facil reage mais devagar, Dificil mais rapido")
	check(ai.block_chance > 0.6 and ai.special_chance > 0.35, "IA Dificil bloqueia e solta especial mais")
	ai.character_id = "zoner"
	ai.special_chance = 1.0
	ai.advance_chance = 0.0 # sem dash de avanco preemptando o especial
	ai.decide(900.0, -1.0, false)
	check(ai._motion_queue.size() > 40, "IA zoner enfileira charge do blast")

	# --- Counter-hit + triangulo no dano (hurtbox) ---
	var hurt1 = p1.get_component("HurtboxComponent")
	var hit2 = p2.get_component("HitboxComponent")
	hit2.damage = 100
	hit2.is_throw = false
	var hp1 = p1.get_component("HealthComponent")
	hp1.heal(hp1.max_health)
	var hp_antes: int = hp1.current_health
	# P1 neutro (sem atacar): so triangulo do zoner.
	hurt1._process_strike(hit2, null)
	var dano_triangulo: int = hp_antes - hp1.current_health
	check(hurt1.last_damage_multiplier > 1.0 and not hurt1.last_counter_hit, "triangulo aplicado sem counter")
	check(dano_triangulo > 100, "dano com vantagem do triangulo (%d > 100)" % dano_triangulo)

	print("Checagens: ", total, " | Falhas: ", falhas)
	print("TESTE FASE F OK" if falhas == 0 else "TESTE FASE F FALHOU")
	quit(1 if falhas else 0)
