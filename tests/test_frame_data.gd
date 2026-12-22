extends SceneTree
# Frame meter + painel de frame data no treino (F11, ideia do SF3comp):
# startup/active/recovery reais lidos do .tres (etapa 2 do
# determinismo) e vantagem on hit/on block medida na pratica.
const FrameDataScript := preload("res://components/ui/FrameData.gd")
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- Calculos puros (FrameData) ---
	check(FrameDataScript.stun_frames(0.22) == 13, "hitstun 0.22s = 13f")
	check(FrameDataScript.stun_frames(0.2) == 12, "hitstun 0.20s = 12f")
	check(FrameDataScript.total_frames(3, 4, 10) == 17, "total 3+4+10 = 17")
	check(FrameDataScript.has_explicit_total(4, 10), "active/recovery > 0 = total explicito")
	check(not FrameDataScript.has_explicit_total(0, 0), "active 0 = sem frame data")
	check(FrameDataScript.has_explicit_total(28, 0), "recovery 0 e legitimo (hitbox ate o fim)")
	# Total 20, conecta no frame 5, stun 18f: restam 15 ocupados -> +3.
	check(FrameDataScript.theoretical_advantage(0.3, 20, 5) == 3, "vantagem teorica +3")
	# Meaty: conecta tarde (frame 10) -> vantagem maior.
	check(FrameDataScript.theoretical_advantage(0.3, 20, 10) == 8, "meaty aumenta vantagem (+8)")
	# Stun curto e recovery longo -> negativo (punivel).
	check(FrameDataScript.theoretical_advantage(0.2, 30, 5) == -13, "vantagem teorica negativa -13")
	check(FrameDataScript.measured_advantage(100, 104) == 4, "vantagem medida +4")
	check(FrameDataScript.measured_advantage(100, 97) == -3, "vantagem medida -3")
	check(FrameDataScript.phase_at(3, 3, 4, 10) == "startup", "frame 3 ainda startup")
	check(FrameDataScript.phase_at(4, 3, 4, 10) == "active", "frame 4 active")
	check(FrameDataScript.phase_at(8, 3, 4, 10) == "recovery", "frame 8 recovery")
	check(FrameDataScript.phase_at(18, 3, 4, 10) == "done", "frame 18 done")
	check(FrameDataScript.format_advantage(4) == "+4", "formata +4")
	check(FrameDataScript.format_advantage(-2) == "-2", "formata -2")
	check(FrameDataScript.format_advantage(null) == "--", "sem medicao formata --")

	# --- Leitura do .tres ---
	var lp = load("res://data/moves/stand_light_punch.tres")
	check(lp != null and lp.startup_frames == 3, "stand_light_punch.tres startup 3")
	check(lp.active_frames == 12 and lp.recovery_frames == 16,
		"stand_light_punch.tres active 12 recovery 16 (total far 31f, fase 3)")
	check(lp.active_frames_close == 12 and lp.recovery_frames_close == 21,
		"stand_light_punch.tres variante close total 36f")
	check(FrameDataScript.stun_frames(lp.hitstun) == 13, "hitstun do .tres = 13f")

	# --- Integracao na cena ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var p1 = cena.get_node("Player1")
	var p2 = cena.get_node("Opponent")
	var mm = cena.get_node("MatchManager")

	mm.set_frame_data_enabled(true)
	check(not mm.frame_data_enabled, "F11 fora do treino nao liga frame data")
	mm.set_training_mode(true)
	for i in 3:
		await physics_frame
	mm.set_frame_data_enabled(true)
	check(mm.frame_data_enabled, "F11 no treino liga frame data")

	# Golpe real do P1: painel le nome/startup do .tres e mede as fases.
	p1.global_position = Vector2(700, 920)
	p2.global_position = Vector2(1400, 920)
	p1.root_fsm.change_state("StandLightPunch", {})
	for i in 4:
		await physics_frame
	var snap: Dictionary = mm.frame_data_snapshot()
	check(snap["move_name"] == "StandLightPunch",
		"painel mostra o golpe atual (veio %s)" % snap["move_name"])
	check(int(snap["startup_tres"]) == 3 and int(snap["startup"]) == 3,
		"startup lido do .tres = 3")
	check(int(snap["hitstun_frames"]) == 13, "hitstun do golpe = 13f no painel")
	check(String(snap["phase"]) in ["startup", "active"],
		"fase ao vivo startup/active (veio %s)" % snap["phase"])
	# Espera o golpe terminar: active do .tres (variante far, p2 longe),
	# total fechado pela contagem.
	for i in 90:
		await physics_frame
		if not bool(mm.frame_data_snapshot()["running"]):
			break
	snap = mm.frame_data_snapshot()
	check(not bool(snap["running"]) and String(snap["phase"]) == "done",
		"golpe terminou e ficou no painel")
	check(int(snap["active"]) == 12 and int(snap["total"]) == 31,
		"active/total do .tres no painel (veio %d/%d)" % [int(snap["active"]), int(snap["total"])])
	check(String(snap["variant"]) == "far", "painel mostra variante far")
	check(not ("(anim)" in mm.frame_data_text()),
		"painel sem marcador (anim) obsoleto")
	check(int(snap["total"]) == int(snap["startup"]) + int(snap["active"]) + int(snap["recovery"]),
		"total = startup+active+recovery")
	check("StandLightPunch" in mm.frame_data_text() and "vantagem hit" in mm.frame_data_text(),
		"texto do painel cita golpe e vantagem")

	# Vantagem medida: strike simulado com P1 livre e P2 em blockstun.
	# P2 entra em BlockState via payload (mesmo caminho da Hurtbox).
	p2.root_fsm.enter({"hit_data": {"hitstun": 0.3, "knockback_x": 0.0,
		"knockback_y": 0.0, "damage": 0, "attack_level": "mid"},
		"query": {"type": "block", "stance": "ground",
		"direction": "backward", "react": "yes"}})
	mm.on_frame_data_strike(p1, true, 0.3, "block")
	check(bool(mm.frame_data_snapshot()["measuring"]), "contato em block inicia medicao")
	for i in 60:
		await physics_frame
		if not bool(mm.frame_data_snapshot()["measuring"]):
			break
	snap = mm.frame_data_snapshot()
	check(snap["advantage_block"] != null, "vantagem on block medida (veio %s)" % str(snap["advantage_block"]))
	check(int(snap["advantage_block"]) > 0,
		"blockstun 0.3s com atacante livre = vantagem positiva")
	check(String(snap["advantage_source"]) == "medida na pratica",
		"fonte da vantagem e a medicao")

	# Knockdown/juggle nao gera vantagem simples.
	mm.on_frame_data_strike(p1, false, 0.3, "juggle")
	check(not bool(mm.frame_data_snapshot()["measuring"]),
		"juggle nao inicia medicao de vantagem")
	check("juggle" in String(mm.frame_data_snapshot()["note"]),
		"nota registra contato sem vantagem simples")

	# Desligar e sair do treino limpam.
	mm.set_frame_data_enabled(false)
	check(not mm.frame_data_enabled, "F11 desliga frame data")
	mm.set_frame_data_enabled(true)
	mm.set_training_mode(false)
	check(not mm.frame_data_enabled, "sair do treino desliga frame data")

	print("TESTE FRAME DATA ", "OK" if falhas == 0 else "FALHOU",
		" (", total, " checagens, ", falhas, " falhas)")
	quit(1 if falhas > 0 else 0)
