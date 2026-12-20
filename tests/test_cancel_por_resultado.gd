extends SceneTree
# Cancel por resultado, etapa 1 (ideia do Castagne): listas
# whiff/block/hit/neutral + golpes ja usados na sequencia, reproduzindo
# exatamente as regras atuais (tier, gatling, self-cancel, hit-confirm,
# limite de special-cancels). Excecao por golpe e etapa 2, nao entra aqui.
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var p1 = cena.get_node("Player1")
	var fsm = p1.get("root_fsm")
	var cancel = p1.get_component("CancelComponent")
	check(cancel != null, "Player1 tem CancelComponent")
	if cancel == null:
		_finish()
		return
	var idle = fsm.find_state_recursive("IdleState")
	var lp = fsm.find_state_recursive("StandLightPunch")
	var lk = fsm.find_state_recursive("StandLightKick")
	var hp = fsm.find_state_recursive("StandHeavyPunch")
	var hadouken = fsm.find_state_recursive("StandHadoukenLight")
	var tatsu = fsm.find_state_recursive("StandTatsumakiLight")
	check(idle != null and lp != null and lk != null and hp != null
		and hadouken != null and tatsu != null, "estados do teste existem")

	# --- Estrutura das listas (padrao = regras historicas) ---
	var listas: Dictionary = cancel.cancel_lists_by_result
	check(listas.has("whiff") and listas.has("block") and listas.has("hit")
		and listas.has("neutral"), "quatro listas por resultado existem")
	check("tier" in listas["whiff"] and "gatling" in listas["whiff"]
		and "self" in listas["whiff"] and not ("special" in listas["whiff"]),
		"whiff libera tier/gatling/self, sem special de hit-confirm")
	check("special" in listas["hit"] and "special" in listas["block"],
		"hit e block liberam special de hit-confirm (contato confirma)")

	# --- Whiff: regras atuais intactas ---
	cancel.reset_combo_state()
	cancel.register_cancel(idle, lp)
	check(cancel.contact_result() == "whiff", "golpe novo comeca em whiff")
	check(cancel.used_moves_in_sequence() == ["StandLightPunch"],
		"sequencia registra o golpe que abriu")
	check(cancel.can_cancel(lp, hp), "whiff: tier light->heavy permitido")
	check(cancel.can_cancel(lp, lk), "whiff: gatling light->light permitido")
	check(cancel.can_cancel(lp, lp), "whiff: self-cancel do LP permitido")
	check(not cancel.can_cancel(hp, lp), "whiff: tier heavy->light barrado")
	check(cancel.can_cancel(lp, hadouken),
		"whiff: special permitido sem hit-confirm exigido (regra atual)")

	# --- Hit: contato muda o resultado, regras iguais ---
	cancel.confirm_hit()
	check(cancel.contact_result() == "hit" and cancel.is_hit_confirmed(),
		"contato marca resultado hit e hit-confirm")
	check(cancel.can_cancel(lp, hp) and cancel.can_cancel(lp, hadouken),
		"hit: tier e special permitidos como antes")

	# --- Block: refina o resultado sem desfazer o hit-confirm ---
	cancel.confirm_block()
	check(cancel.contact_result() == "block" and cancel.is_hit_confirmed(),
		"defesa marca block mantendo hit-confirm historico")
	check(cancel.can_cancel(lp, hadouken), "block: special permitido como antes")

	# --- Hit-confirm exigido: whiff barra special, hit/block liberam ---
	cancel.require_hit_to_special_cancel = true
	cancel.reset_combo_state()
	cancel.register_cancel(idle, lp)
	check(not cancel.can_cancel(lp, hadouken),
		"hit-confirm exigido: whiff barra special")
	cancel.confirm_hit()
	check(cancel.can_cancel(lp, hadouken),
		"hit-confirm exigido: hit libera special")
	cancel.confirm_block()
	check(cancel.can_cancel(lp, hadouken),
		"hit-confirm exigido: block libera special (contato confirma)")
	cancel.require_hit_to_special_cancel = false

	# --- Anti-loop: golpe ja usado nao repete fora do self-cancel ---
	cancel.reset_combo_state()
	cancel.register_cancel(idle, lp)
	cancel.register_cancel(lp, lk)
	check(cancel.used_moves_in_sequence() == ["StandLightPunch", "StandLightKick"],
		"sequencia acumula golpes usados")
	check(not cancel.can_cancel(lk, lp),
		"anti-loop: voltar pro LP ja usado e barrado")
	check(not cancel.can_cancel(lk, lk),
		"anti-loop: repetir LK sem self-cancel e barrado")
	check(cancel.can_cancel(lk, hp), "anti-loop: golpe novo continua permitido")
	cancel.reset_combo_state()
	cancel.register_cancel(idle, lp)
	check(cancel.can_cancel(lp, lp),
		"self-cancel permitido repete mesmo estando na lista")

	# --- Limite de special-cancels intacto ---
	cancel.max_special_cancels_per_combo = 1
	cancel.reset_combo_state()
	cancel.register_cancel(idle, lp)
	cancel.register_cancel(lp, hadouken)
	check(not cancel.can_cancel(hp, tatsu),
		"limite de 1 special-cancel por combo continua barrando o segundo")
	cancel.max_special_cancels_per_combo = 0

	# --- Reset ao voltar pro neutro ---
	cancel.register_cancel(hadouken, idle)
	check(cancel.contact_result() == "neutral"
		and cancel.used_moves_in_sequence().is_empty(),
		"voltar ao neutro limpa resultado e golpes usados")
	cancel.register_cancel(idle, lk)
	check(cancel.can_cancel(lk, lp),
		"sequencia nova pode reusar golpe da anterior")
	_finish()

func _finish() -> void:
	print("CANCEL POR RESULTADO: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
