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

@export var throw_tech_window_msec: int = 117 # ~7 frames a 60fps

func _on_initialized() -> void:
	super._on_initialized()
	if area_2d and not area_2d.area_entered.is_connected(_on_area_entered):
		area_2d.area_entered.connect(_on_area_entered)

func _resolve_throw_hitbox(area: Area2D) -> HitboxComponent:
	var p := area.get_parent()
	if p == null:
		return null
	if p is HitboxComponent and p.is_throw and p.is_active():
		return p
	if p is CharacterBody2D and p.has_method("get_component"):
		var hb = p.get_component("HitboxComponent")
		if hb is HitboxComponent and hb.area_2d == area and hb.is_throw and hb.is_active():
			return hb
	return null

func _on_area_entered(area: Area2D) -> void:
	if StrikeResolver.should_suppress_entry(area_2d, area):
		return # par ja sobreposto no snapshot restaurado (etapa 3)
	var hit_node := _resolve_throw_hitbox(area)
	if hit_node == null or not fighter or hit_node.fighter == fighter:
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
	# ThrownState rodava sem tirar vida).
	if target_type == "grabbed" and health and health.has_method("take_damage") \
			and int(entry.get("damage", 0)) > 0:
		health.take_damage(int(entry["damage"]))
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

	# Invuln temporária deferred pra evitar erro durante flush de sinais da Area2D.
	call_deferred("start_invuln", 0.55, "thrown")
	var hurtbox = fighter.get_component("HurtboxComponent")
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
