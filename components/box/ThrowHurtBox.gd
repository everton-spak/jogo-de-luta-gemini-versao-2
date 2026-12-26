class_name ThrowHurtboxComponent
extends BoxComponent

# Recebe agarrões (hitbox.is_throw=true). Antes de virar grab, checa janela de
# THROW TECH: se o defensor apertou LK+HP nos últimos `throw_tech_window_msec`,
# rola pra ThrowTechState em vez de ThrownState.
#
# Query inclui "react": "yes" pra rotear pra HurtFSM corretamente.
#
# Resolucao simultanea (2026-12-17): o contato e enfileirado no
# StrikeResolver com snapshot do tech, igual aos strikes. Regras do
# lote: strike limpo do defensor no arremessador no mesmo frame
# cancela o throw; throw x throw simultaneo vira tech dos dois.

const RollbackSessionScript := preload("res://components/game/RollbackSession.gd")

@export var throw_tech_window_msec: int = 117 # ~7 frames a 60fps

# Contato detectado pelo SimPhysics (entered hitbox de throw x
# throw hurtbox): enfileira no StrikeResolver com snapshot do
# tech, igual ao antigo callback de area da engine.
func enqueue_contact(hit_node: HitboxComponent) -> void:
	if hit_node == null or not hit_node.is_throw or not fighter \
			or hit_node.fighter == fighter:
		return

	var main_fsm = fighter.get_component("StateMachine")
	if not main_fsm:
		return

	var tags: Array[String] = main_fsm.get_tags()
	if "Invincible" in tags or "KO" in tags or "Knockdown" in tags or "Thrown" in tags or "TechRecovery" in tags:
		return

	StrikeResolver.enqueue({
		"kind": "throw",
		"throwbox": self,
		"attacker": hit_node.fighter,
		"defender": fighter,
		"damage": hit_node.damage,
		"combo_budget_cost": int(hit_node.combo_budget_cost),
		"hitstop_duration": hit_node.hitstop_duration,
		"tech": _detect_throw_tech(),
	})

# Chamado pelo StrikeResolver no fim do frame da deteccao, ja com as
# regras do lote aplicadas (cancelado/force_tech vem na entry).
func resolve_queued_throw(entry: Dictionary) -> void:
	if not fighter or not is_instance_valid(fighter):
		return
	var main_fsm = fighter.get_component("StateMachine")
	if not main_fsm:
		return
	# Defensor morreu por strike do mesmo lote: nao agarra cadaver.
	var health = fighter.get_component("HealthComponent")
	if health and health.current_health <= 0:
		return

	var target_type: String = "throw_tech" \
		if bool(entry.get("tech", false)) or bool(entry.get("force_tech", false)) \
		else "grabbed"
	var attacker = entry.get("attacker")

	var payload := {
		"hit_data": {
			"attacker": attacker,
		},
		"query": {
			"type": target_type,
			"stance": "any",
			"direction": "any",
			"react": "yes",
		}
	}
	# Fase E: grab que não foi techado aplica o dano do golpe (antes o
	# ThrownState rodava sem tirar vida). Orcamento de combo:
	# grab que conecta acumula o custo e, com o medidor no
	# teto, o dano cai pelo fator declarado (tech nao acumula;
	# a coreografia do arremesso nao ganha pushback extra).
	if target_type == "grabbed":
		var throw_damage := int(entry.get("damage", 0))
		if fighter.has_method("register_combo_budget_hit"):
			var budget: Dictionary = \
				fighter.register_combo_budget_hit(
					int(entry.get("combo_budget_cost", 0)))
			var factor := float(budget["damage_factor"])
			if factor != 1.0 and throw_damage > 0:
				throw_damage = maxi(1, int(round(
					throw_damage * factor)))
		if health and health.has_method("take_damage") \
				and throw_damage > 0:
			health.take_damage(throw_damage)
	main_fsm.enter(payload)

	# Hit-confirm/hitstop do arremessador so quando o throw resolve
	# (grab ou tech); throw cancelado por strike nao confirma. Antes
	# isso vinha do callback da hitbox, sem saber do lote.
	if attacker and is_instance_valid(attacker) and attacker.has_method("get_component"):
		var atk_hitstop = attacker.get_component("HitstopComponent")
		if atk_hitstop:
			atk_hitstop.start_hitstop(float(entry.get("hitstop_duration", 0.0)))
		var atk_cancel = attacker.get_component("CancelComponent")
		if atk_cancel and atk_cancel.has_method("confirm_hit"):
			atk_cancel.confirm_hit()

	# Invuln temporária deferred: entra no fim do frame da resolucao.
	# No passo manual do rollback (etapa 5) o deferred da engine so
	# rodaria no idle, depois da re-simulacao inteira: registra na
	# fila da sessao, drenada no fim de cada frame re-simulado.
	var hurtbox = fighter.get_component("HurtboxComponent")
	if RollbackSessionScript.manual_stepping:
		RollbackSessionScript.defer(Callable(self, "start_invuln").bind(0.55, "thrown"))
		if hurtbox and hurtbox.has_method("start_invuln"):
			RollbackSessionScript.defer(
				Callable(hurtbox, "start_invuln").bind(0.55, "thrown"))
	else:
		call_deferred("start_invuln", 0.55, "thrown")
		if hurtbox and hurtbox.has_method("start_invuln"):
			hurtbox.call_deferred("start_invuln", 0.55, "thrown")

func _detect_throw_tech() -> bool:
	var input_buffer = fighter.get_component("InputBufferComponent")
	if not input_buffer or not input_buffer.history:
		return false
	var history = input_buffer.history
	# Ambos botões precisam estar buffered dentro da janela curta.
	# Tipo explícito (não :=) porque history vem como Variant da prop do InputBuffer.
	var lk_recent: bool = history.is_action_buffered("kick_light", throw_tech_window_msec)
	var hp_recent: bool = history.is_action_buffered("punch_heavy", throw_tech_window_msec)
	return lk_recent and hp_recent
