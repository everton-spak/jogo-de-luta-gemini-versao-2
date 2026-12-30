class_name HurtboxComponent
extends BoxComponent

# Emitido quando um golpe conecta neste lutador (hit ou block), depois de
# decidir a reacao. Consumido pelo frame data do treino (MatchManager, F11)
# pra medir vantagem on hit/on block. Nao altera dano nem reacao.
signal strike_received(attacker: Node, is_blocking: bool, hitstun_sec: float, target_type: String)

# Recebe golpes não-throw (throws caem no ThrowHurtboxComponent). Decide o tipo
# de reação (hurt/block/ko/juggle), calcula dano com combo scaling, aplica
# hitstop, e roteia a FSM pro estado correspondente na HurtFSM via query.
#
# A query SEMPRE inclui "react": "yes" pra rotear pra HurtFSM em vez de
# MovementStateMachine (que ganharia o empate por ordem na cena).

# Fase F: ultimo multiplicador aplicado (triangulo x counter-hit) e se
# o ultimo hit foi counter — lidos por teste/debug.
var last_damage_multiplier: float = 1.0
var last_counter_hit: bool = false
# Orcamento de combo no defensor (sem burst): ultimo
# resultado aplicado, lido por teste/debug/F11.
var last_combo_budget_above_cap: bool = false
var last_combo_budget_damage_factor: float = 1.0
var last_combo_budget_pushback_factor: float = 1.0
var last_combo_budget_corner_transfer: float = 0.0
# Golpe condicional de uso limitado: ultimo disparo
# aplicado neste defensor, lido por teste/debug/F11.
var last_conditional_fired: bool = false
var last_conditional_damage_multiplier: float = 1.0
var last_conditional_launch: bool = false
# Status temporario empilhavel: ultimo status aplicado
# neste defensor, lido por teste/debug/F11.
var last_status_applied: String = ""
# Janela de armadura declarativa: ultimo resultado
# neste defensor, lido por teste/debug/F11.
var last_armor_absorbed: bool = false
var last_armor_remaining: int = -1
var last_armor_multiplier: float = 1.0

# Contato detectado pelo SimPhysics (entered hitbox x hurtbox, ou
# projetil x hurtbox): enfileira no StrikeResolver com snapshot do
# defensor, igual ao antigo callback de area da engine.
func enqueue_contact(hb: HitboxComponent, contact_point: Vector2,
		src_x: float, projectile: Node = null) -> void:
	if hb == null or hb.is_throw:
		return
	# Nunca apanha do próprio golpe/projétil.
	if hb.fighter == fighter:
		return
	if not fighter:
		return
	var main_fsm = fighter.get_component("StateMachine")
	if not main_fsm:
		return
	# Snapshot do defensor no frame da deteccao: e ele que decide
	# bloqueio/counter/invencibilidade na resolucao, nao o estado ja
	# mutado por outro golpe do mesmo lote (trade simultaneo).
	var tags = main_fsm.get_tags()
	if "Invincible" in tags or "KO" in tags:
		return
	var snap := _make_snapshot(hb, contact_point, src_x, main_fsm, tags)
	StrikeResolver.enqueue({
		"kind": "strike",
		"hurtbox": self,
		"attacker": hb.fighter,
		"defender": fighter,
		"is_blocking": snap["is_blocking"],
		"snapshot": snap,
		"hitbox": hb,
		"projectile": projectile,
	})

# Fotografa tudo que a resolucao precisa: dados do golpe (a hitbox
# pode ser reconfigurada depois) e estado do defensor neste frame.
func _make_snapshot(hit_node: HitboxComponent, contact_point: Vector2,
		src_x: float, main_fsm, tags) -> Dictionary:
	var input_buffer = fighter.get_component("InputBufferComponent")
	var current_stance: String = _current_stance(main_fsm)
	var dir_string: String = "N"
	if input_buffer and input_buffer.interpreter \
			and input_buffer.interpreter.has_method("get_direction_string"):
		dir_string = input_buffer.interpreter.get_direction_string()
	var is_blocking := false
	var block_stance: String = current_stance
	var can_block: bool = fighter.is_on_floor() and not ("Attacking" in tags) \
		and not ("Hurt" in tags and not "Blocking" in tags)
	if can_block:
		if dir_string == "B" and hit_node.attack_level != "low":
			is_blocking = true
			block_stance = "ground"
		elif dir_string == "DB" and hit_node.attack_level != "high":
			is_blocking = true
			block_stance = "crouch"
	# Defensor na recovery do golpe dele (gatilho punish do
	# golpe condicional): fase do AttackComponent ou folha
	# de projetil em recovery ou folha de ataque ja passou
	# startup+active.
	var def_in_recovery := false
	if "Attacking" in tags:
		var def_atk = fighter.get_component("AttackComponent")
		if def_atk and def_atk.has_method("current_phase") \
				and String(def_atk.current_phase()) == "recovery":
			def_in_recovery = true
		var def_leaf = main_fsm.get_active_leaf() \
			if main_fsm.has_method("get_active_leaf") else null
		if def_leaf:
			if def_leaf.get("_in_recovery") == true:
				def_in_recovery = true
			elif int(def_leaf.get("cancel_tier_dim")) >= 1 \
					and int(def_leaf.get("startup_frames")) \
					+ int(def_leaf.get("active_frames")) > 0 \
					and int(def_leaf.state_frames) >= \
					int(def_leaf.get("startup_frames")) \
					+ int(def_leaf.get("active_frames")):
				def_in_recovery = true
	return {
		"tags": tags.duplicate(),
		"defender_in_recovery": def_in_recovery,
		"stance": current_stance,
		"is_blocking": is_blocking,
		"block_stance": block_stance,
		"attacker": hit_node.fighter,
		"damage": hit_node.damage,
		"hitstun_duration": hit_node.hitstun_duration,
		"hitstop_duration": hit_node.hitstop_duration,
		"knockback_force": hit_node.knockback_force,
		"attack_level": hit_node.attack_level,
		"combo_budget_cost": int(hit_node.combo_budget_cost),
		"conditional_trigger": String(hit_node.conditional_trigger),
		"conditional_uses": int(hit_node.conditional_uses_per_match),
		"conditional_multiplier": float(
			hit_node.conditional_damage_multiplier),
		"conditional_launch": bool(hit_node.conditional_launch),
		"conditional_move": String(hit_node.conditional_move_name),
		"status_id": String(hit_node.status_id),
		"status_duration": int(hit_node.status_duration_frames),
		"status_clear_on_hit": bool(hit_node.status_clear_on_hit),
		# Armadura do golpe do defensor no frame da
		# deteccao (janela/tipos/hits da execucao).
		"armor_decl": fighter.current_armor_declaration()
			if fighter.has_method(
				"current_armor_declaration") else {},
		# Corpo-a-corpo: hitbox filha de componente do lutador.
		# Projétil: filha do no do projetil (sem recuo no canto).
		"melee": hit_node.get_parent() is Component,
		"src_x": src_x,
		"contact_point": contact_point,
	}

# Chamado pelo StrikeResolver no fim do frame da deteccao.
func resolve_queued_strike(entry: Dictionary) -> void:
	var snap: Dictionary = entry.get("snapshot", {})
	snap["trade"] = bool(entry.get("trade", false))
	var processed: bool = _process_strike(entry.get("hitbox"),
		snap)
	# Projéteis somem ao acertar quando o golpe conectou (não se o alvo estava invencível/KO).
	# Normalmente o proprio projétil ja se consumiu na deteccao
	# (com hit-confirm); aqui e so a rede de seguranca.
	if processed:
		var projectile = entry.get("projectile")
		if projectile and is_instance_valid(projectile) \
				and projectile.has_method("_on_hit"):
			projectile._on_hit()

# Stance real do lutador. O current_state da raiz é uma pasta (stance "any"),
# então olhamos o chão e o estado folha ativo.
func _current_stance(main_fsm) -> String:
	if not fighter.is_on_floor():
		return "air"
	if main_fsm.has_method("get_active_leaf"):
		var leaf = main_fsm.get_active_leaf()
		if leaf and leaf.stance_dim == "crouch":
			return "crouch"
	return "ground"

# Resolve um strike. Com snapshot (caminho normal, via StrikeResolver),
# bloqueio/counter/stance vem do frame da deteccao; sem snapshot
# (chamada direta de teste), fotografa na hora, comportamento antigo.
func _process_strike(hit_node: HitboxComponent,
		snap: Dictionary = {}) -> bool:
	if not fighter: return false

	var main_fsm = fighter.get_component("StateMachine")
	if not main_fsm: return false

	if snap.is_empty():
		if hit_node == null:
			return false
		var live_tags = main_fsm.get_tags()
		# PASSO 1: I-Frames ou já em KO — golpe absorvido sem efeito.
		if "Invincible" in live_tags or "KO" in live_tags:
			return false
		snap = _make_snapshot(hit_node,
			fighter.global_position + Vector2(0, -80),
			hit_node.world_center().x if hit_node.fighter else fighter.global_position.x,
			main_fsm, live_tags)

	# PASSO 2 (bloqueio High/Low) ja foi decidido no snapshot.
	var tags: Array = snap["tags"]
	var current_stance: String = snap["stance"]
	var is_blocking: bool = snap["is_blocking"]
	var block_stance: String = snap["block_stance"]
	var atk_fighter = snap["attacker"]
	var base_damage: int = snap["damage"]
	var hitstun_dur: float = snap["hitstun_duration"]
	var hitstop_dur: float = snap["hitstop_duration"]
	var knockback: Vector2 = snap["knockback_force"]
	var attack_level: String = snap["attack_level"]

	# PASSO 3: Dano base + combo scaling. Se não estava em hitstun, é um combo novo.
	var final_damage: int = base_damage
	var combo_manager = fighter.get_component("ScalingComboComponent")
	if combo_manager:
		if not ("Hurt" in tags or "Juggling" in tags) and combo_manager.has_method("reset_combo"):
			combo_manager.reset_combo()
		if not is_blocking and combo_manager.has_method("process_hit"):
			final_damage = int(combo_manager.process_hit(base_damage))

	# PASSO 3.5 (Fase F): triangulo de arquetipos + counter-hit.
	# Espelho/sem CharacterData = 1.0 (numeros atuais intactos).
	# Counter-hit: acertar o defensor durante o ataque dele, se o
	# personagem atacante tiver counter_hit_multiplier > 1 (Zoner: 1.25).
	last_damage_multiplier = 1.0
	last_counter_hit = false
	var atk_data = atk_fighter.get("character_data") if atk_fighter else null
	var def_data = fighter.get("character_data")
	if atk_data and def_data:
		last_damage_multiplier = atk_data.damage_multiplier_vs(def_data)
	if not is_blocking and atk_data and atk_data.counter_hit_multiplier > 1.0 \
			and "Attacking" in tags:
		last_counter_hit = true
		last_damage_multiplier *= atk_data.counter_hit_multiplier
	if last_damage_multiplier != 1.0 and final_damage > 0:
		final_damage = maxi(1, int(round(final_damage * last_damage_multiplier)))

	# PASSO 3.55: janela de armadura declarativa do
	# golpe do defensor (Tekken 8, Power Crush). Dentro
	# da janela e do tipo declarado, absorve: toma o
	# dano (x multiplicador declarado) sem hitstun nem
	# interrupcao, a transicao do golpe continua. Block
	# nao consome; baixo fora dos tipos e throw vencem;
	# trade absorve dos dois lados; projetil conta pelo
	# attack_level. Candidato aqui, consumo so depois
	# de saber que nao e KO (KO vence, nao consome).
	# Absorvido nao enche orcamento de combo, nao
	# dispara golpe condicional nem stun/dizzy; status
	# do contato limpo ainda aplica. Desligado nos
	# dados = numeros atuais.
	last_armor_absorbed = false
	last_armor_remaining = -1
	last_armor_multiplier = 1.0
	var armor_decl: Dictionary = snap.get("armor_decl", {})
	var armor_candidate := false
	if fighter.has_method("armor_candidate"):
		armor_candidate = fighter.armor_candidate(
			armor_decl, attack_level, is_blocking)
	if armor_candidate:
		last_armor_multiplier = float(
			armor_decl.get("multiplier", 1.0))
		if last_armor_multiplier != 1.0 \
				and final_damage > 0:
			final_damage = maxi(1, int(round(
				final_damage
				* last_armor_multiplier)))

	# PASSO 3.6: orcamento de combo no defensor (versao do
	# autor, sem burst). Block nao acumula nem sofre fator.
	# Hit registra o custo no medidor do defensor; se o
	# medidor ja estava no teto (reset antes de esvaziar), o
	# dano cai pelo fator declarado e o pushback cresce pelo
	# fator declarado. Custo 0/fatores 1.0 = numeros atuais.
	last_combo_budget_above_cap = false
	last_combo_budget_damage_factor = 1.0
	last_combo_budget_pushback_factor = 1.0
	last_combo_budget_corner_transfer = 0.0
	var budget_pushback_factor := 1.0
	if not is_blocking and not armor_candidate \
			and fighter.has_method(
			"register_combo_budget_hit"):
		var budget: Dictionary = fighter.register_combo_budget_hit(
			int(snap.get("combo_budget_cost", 0)))
		last_combo_budget_above_cap = bool(budget["above_cap"])
		last_combo_budget_damage_factor = float(
			budget["damage_factor"])
		budget_pushback_factor = float(budget["pushback_factor"])
		last_combo_budget_pushback_factor = budget_pushback_factor
		if last_combo_budget_damage_factor != 1.0 \
				and final_damage > 0:
			final_damage = maxi(1, int(round(
				final_damage * last_combo_budget_damage_factor)))
		if budget_pushback_factor != 1.0:
			knockback = Vector2(
				knockback.x * budget_pushback_factor,
				knockback.y)

	# PASSO 3.7: golpe condicional de uso limitado (Mortal
	# Kombat 11). Dispara so no contato limpo com o gatilho
	# cumprido (counter/punish/whiffs_seguidos), consumindo
	# 1 uso da partida do atacante; block/whiff/trade nao
	# disparam nem consomem. Dano multiplica apos scaling,
	# triangulo/counter e orcamento, minimo 1; launch joga
	# o knockback pra cima e a reacao vira juggle (KO e
	# dizzy continuam vencendo). Desligado nos dados =
	# numeros atuais.
	last_conditional_fired = false
	last_conditional_damage_multiplier = 1.0
	last_conditional_launch = false
	var conditional_launch_applied := false
	if not is_blocking and not armor_candidate \
			and atk_fighter \
			and is_instance_valid(atk_fighter) \
			and atk_fighter.has_method("resolve_conditional_hit"):
		var cond: Dictionary = atk_fighter.resolve_conditional_hit(
			String(snap.get("conditional_move", "")),
			String(snap.get("conditional_trigger", "")),
			int(snap.get("conditional_uses", 0)),
			float(snap.get("conditional_multiplier", 1.0)),
			bool(snap.get("conditional_launch", false)),
			{
				"is_blocking": is_blocking,
				"trade": bool(snap.get("trade", false)),
				"defender_attacking": "Attacking" in tags,
				"defender_in_recovery": bool(
					snap.get("defender_in_recovery", false)),
			})
		if bool(cond.get("fired", false)):
			last_conditional_fired = true
			last_conditional_damage_multiplier = float(
				cond.get("damage_multiplier", 1.0))
			last_conditional_launch = bool(
				cond.get("launch", false))
			if last_conditional_damage_multiplier != 1.0 \
					and final_damage > 0:
				final_damage = maxi(1, int(round(
					final_damage
					* last_conditional_damage_multiplier)))
			if last_conditional_launch:
				conditional_launch_applied = true
				knockback = Vector2(knockback.x, minf(
					knockback.y,
					Fighter.CONDITIONAL_LAUNCH_KNOCKBACK_Y))

	# PASSO 3.8: status temporario empilhavel (Persona 4
	# Arena Ultimax, ailments). Aplica no defensor so no
	# contato limpo (block nao aplica; trade aplica nos
	# dois lados, cada resolucao aplica o seu). Quem acertou
	# limpo se livra dos proprios status clear_on_hit
	# (block/trade nao limpam). Desligado nos dados =
	# nada acontece.
	last_status_applied = ""
	if not is_blocking:
		if not bool(snap.get("trade", false)) \
				and atk_fighter \
				and is_instance_valid(atk_fighter) \
				and atk_fighter.has_method(
					"clear_statuses_on_hit"):
			atk_fighter.clear_statuses_on_hit()
		if fighter.has_method("apply_status") \
				and fighter.apply_status(
					String(snap.get("status_id", "")),
					int(snap.get("status_duration", 0)),
					bool(snap.get(
						"status_clear_on_hit", true))):
			last_status_applied = String(
				snap.get("status_id", ""))

	# PASSO 4: Direção do hit (pra espelhar knockback corretamente).
	var src_x: float = snap["src_x"]
	var hit_dir: float = sign(fighter.global_position.x - src_x)
	if hit_dir == 0.0:
		hit_dir = 1.0

	var contact_point: Vector2 = snap["contact_point"]

	# Canto: o afastamento EXTRA do orcamento que nao cabe
	# antes da parede transfere pro atacante recuar durante o
	# hitstun (so corpo-a-corpo; projétil de longe nao empurra
	# o dono). No meio da tela o defensor afasta mais e nada
	# transfere.
	if not is_blocking and budget_pushback_factor > 1.0 \
			and bool(snap.get("melee", false)) \
			and atk_fighter and is_instance_valid(atk_fighter) \
			and atk_fighter.has_method(
				"start_combo_budget_recoil"):
		var extra_vel := absf(float(snap["knockback_force"].x)) \
			* (budget_pushback_factor - 1.0)
		if extra_vel > 0.0:
			var room := Fighter.ARENA_MAX_X \
				- fighter.global_position.x if hit_dir > 0.0 \
				else fighter.global_position.x \
				- Fighter.ARENA_MIN_X
			room = maxf(room, 0.0)
			var extra_travel := \
				Fighter.combo_budget_pushback_travel(
					extra_vel, hitstun_dur)
			var transfer := 0.0
			if extra_travel > 0.0 and room < extra_travel:
				transfer = clampf(
					1.0 - room / extra_travel, 0.0, 1.0)
			last_combo_budget_corner_transfer = transfer
			if transfer > 0.0:
				atk_fighter.start_combo_budget_recoil(
					-hit_dir * extra_vel * transfer,
					maxi(1, int(round(hitstun_dur * 60.0))))

	# Hitstop pra dar peso ao impacto.
	var my_hitstop = fighter.get_component("HitstopComponent")
	if my_hitstop:
		my_hitstop.start_hitstop(hitstop_dur)

	# PASSO 5: Decide tipo da reação e aplica dano.
	var health = fighter.get_component("HealthComponent")
	var target_type: String

	if is_blocking:
		target_type = "block"
		# Ataques especiais (>=70 dmg base) dão chip damage; normais dão 0 no block.
		final_damage = maxi(1, int(final_damage * 0.1)) if base_damage >= 70 else 0

		# GUARD METER: consome a barra. Se ZEROU → roteia pra GuardBrokenState.
		var guard_system = fighter.get_component("GuardMeterComponent")
		if guard_system and guard_system.has_method("consume_from_block"):
			if guard_system.consume_from_block(attack_level):
				target_type = "guard_broken"
	else:
		var future_hp: int = (health.current_health - final_damage) if health else 1
		if armor_candidate and future_hp > 0:
			# Absorveu: consome 1 hit, sem stun/hitstun/
			# knockback e sem rotear pra HurtFSM.
			target_type = "armor"
			last_armor_remaining = \
				fighter.consume_armor(armor_decl)
			last_armor_absorbed = \
				last_armor_remaining >= 0
			if not last_armor_absorbed:
				armor_candidate = false
				target_type = "hurt"
		else:
			# STUN: adiciona à StunBar antes de decidir o tipo. Se encher, vai pra dizzy.
			var stun_system = fighter.get_component("StunSystemComponent")
			var would_dizzy: bool = false
			if stun_system and stun_system.has_method("add_from_hit"):
				would_dizzy = stun_system.add_from_hit(attack_level)
			if future_hp <= 0:
				target_type = "ko"          # KO vence tudo (morreu)
			elif would_dizzy:
				target_type = "dizzy"        # Stun bar encheu → dizzy
			elif current_stance == "air" or knockback.y < -100 \
					or conditional_launch_applied:
				target_type = "juggle"
			else:
				target_type = "hurt"

	if health and health.has_method("take_damage") and final_damage > 0:
		health.take_damage(final_damage)

	# Ganho de Super Meter estilo KOF (atacante +8 hit / +4 block; defensor +4 hit / +2 block)
	var atk_meter: float = 4.0 if is_blocking else 8.0
	var def_meter: float = 2.0 if is_blocking else 4.0
	if atk_fighter and is_instance_valid(atk_fighter):
		var atk_bar = atk_fighter.get_component("MeterBar")
		if atk_bar and atk_bar.has_method("add"):
			atk_bar.add(atk_meter)
	var def_bar = fighter.get_component("MeterBar")
	if def_bar and def_bar.has_method("add"):
		def_bar.add(def_meter)

	# Camera Shake proporcional ao peso do impacto
	var cam = get_tree().get_first_node_in_group("fight_camera") if get_tree() else null
	if cam and cam.has_method("add_shake"):
		if target_type == "ko":
			cam.add_shake(22.0, 0.35)
		elif target_type == "armor":
			cam.add_shake(4.0, 0.07)
		elif not is_blocking and (target_type == "juggle" or base_damage >= 80):
			cam.add_shake(12.0, 0.16)
		elif not is_blocking:
			cam.add_shake(5.0, 0.08)
		else:
			cam.add_shake(3.0, 0.06)

	# PASSO 6: Roteia pra HurtFSM via query. "react": "yes" garante que vence o
	# scoring contra MovementStateMachine/AttackStateMachine.
	var stance_for_query: String = block_stance if is_blocking else current_stance
	var payload := {
		"hit_data": {
			"hitstun": hitstun_dur,
			"knockback_x": absf(knockback.x) * hit_dir,
			"knockback_y": knockback.y,
			"attacker": atk_fighter,
			"damage": final_damage,
			"attack_level": attack_level,
			"contact_point": contact_point,
		},
		"query": {
			"type": target_type,
			"stance": stance_for_query,
			"direction": ("backward" if is_blocking else "any"),
			"react": "yes",
		}
	}

	# Cancel por resultado: avisa o atacante que o contato foi defendido,
	# pra lista "block" valer na janela de cancel dele. Nao desfaz o
	# hit-confirm (contato sempre confirmou, comportamento historico).
	if is_blocking and atk_fighter and is_instance_valid(atk_fighter):
		var atk_cancel = atk_fighter.get_component("CancelComponent")
		if atk_cancel and atk_cancel.has_method("confirm_block"):
			atk_cancel.confirm_block()

	if target_type != "armor":
		main_fsm.enter(payload)
	strike_received.emit(atk_fighter, is_blocking, hitstun_dur, target_type)
	return true
