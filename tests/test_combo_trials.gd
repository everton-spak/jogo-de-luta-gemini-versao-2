extends SceneTree
# Combo Trials guiados no treino (F9 liga/desliga, F10 pula): sequencias
# por personagem em data/trials/*.tres, passo marca no hit-confirm certo,
# golpe errado/timeout reinicia a tentativa, completar avanca pro proximo.
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- Dados: 3 trials por personagem, validos ---
	for cid in ["balanced", "zoner"]:
		var count := 0
		for i in range(1, 4):
			var d = load("res://data/trials/%s_%d.tres" % [cid, i])
			if d and d.is_valid() and d.character_id == cid:
				count += 1
		check(count == 3, "3 trials validos para " + cid)

	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var p1 = cena.get_node("Player1")
	var mm = cena.get_node("MatchManager")
	check(p1.character_id == "balanced", "P1 balanced por padrao")

	# Trials so ligam no treino.
	mm.set_combo_trials(true)
	check(not mm.trials_enabled, "F9 fora do treino nao liga trials")
	mm.set_training_mode(true)
	for i in 3:
		await physics_frame
	mm.set_combo_trials(true)
	check(mm.trials_enabled and mm.trial_index == 0 and mm.trial_step == 0,
		"F9 no treino liga no trial 1 passo 0")
	check(mm.current_trial() != null and mm.current_trial().character_id == "balanced",
		"trial atual e do personagem do P1")
	check("[>]" in mm.trial_checklist_text() and "LP" in mm.trial_checklist_text(),
		"checklist mostra passo atual")

	# Passo certo marca; golpe errado com progresso reinicia.
	mm.on_trial_hit("StandLightPunch")
	check(mm.trial_step == 1, "hit-confirm certo marca o passo")
	mm.on_trial_hit("StandHeavyKick")
	check(mm.trial_step == 0, "golpe errado reinicia a tentativa")

	# Timeout entre passos reinicia.
	mm.on_trial_hit("StandLightPunch")
	check(mm.trial_step == 1, "passo marca de novo apos erro")
	mm.tick_combo_trials(mm.current_trial().timeout_sec + 0.1)
	check(mm.trial_step == 0, "timeout entre passos reinicia")

	# Completar a sequencia avanca pro proximo trial.
	for move_name in mm.current_trial().steps:
		mm.on_trial_hit(move_name)
	check(mm.trial_index == 1 and mm.trial_step == 0,
		"completar trial 1 avanca pro trial 2")

	# F10 (advance_trial sem completar) pula.
	mm.advance_trial(false)
	check(mm.trial_index == 2, "pular avanca pro trial 3")

	# Hit-confirm real: signal do CancelComponent alimenta os trials.
	mm.advance_trial(false) # volta pro trial 1 (wrap)
	check(mm.trial_index == 0, "depois do ultimo trial volta pro primeiro")
	var cancel1 = p1.get_component("CancelComponent")
	cancel1.confirm_hit("StandLightPunch")
	check(mm.trial_step == 1, "signal hit_confirmed do CancelComponent marca passo")

	# Desligar limpa; sair do treino tambem.
	mm.set_combo_trials(false)
	check(not mm.trials_enabled and mm.trial_checklist_text() == "",
		"F9 desliga e limpa checklist")
	mm.set_combo_trials(true)
	mm.set_training_mode(false)
	check(not mm.trials_enabled, "sair do treino desliga trials")

	# Trials do Zoner quando P1 e o Zoner.
	mm.select_character(1)
	mm.set_training_mode(true)
	for i in 3:
		await physics_frame
	mm.set_combo_trials(true)
	check(mm.current_trial() != null and mm.current_trial().character_id == "zoner",
		"P1 zoner recebe trials do zoner")
	check("Blast" in mm.trial_checklist_text(), "checklist do zoner cita o Blast")

	print("TESTE COMBO TRIALS ", "OK" if falhas == 0 else "FALHOU",
		" (", total, " checagens, ", falhas, " falhas)")
	quit(1 if falhas > 0 else 0)
