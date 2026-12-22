extends SceneTree
# Prompts dinamicos por dispositivo (ideia do DARKLINGS): prompt le o
# binding real do rebinding F12, troca de rotulo com o ultimo
# dispositivo usado e, sem binding naquele dispositivo, mostra o
# binding real com prefixo -- nunca vazio nem tecla errada.
const KeyBindingsScript := preload("res://components/input/KeyBindings.gd")
const InputPromptsScript := preload("res://components/input/InputPrompts.gd")
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _key(code: int, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	ev.pressed = pressed
	ev.echo = echo
	return ev

func _joy(code: int, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = code as JoyButton
	ev.pressed = pressed
	return ev

func _init() -> void:
	KeyBindingsScript.defaults()
	KeyBindingsScript.restore_defaults()
	InputPromptsScript.reset_last_device()

	# --- Prompt le o binding padrao e muda ao remapear ---
	check(InputPromptsScript.prompt_for("p1_punch_light") == "A",
		"prompt padrao do LP e A")
	check("A LP" in InputPromptsScript.p1_prompt_line(),
		"linha de prompts mostra A LP")
	KeyBindingsScript.rebind("p1_punch_light", {"type": "key", "code": KEY_Q})
	check(InputPromptsScript.prompt_for("p1_punch_light") == "Q",
		"remapear LP pra Q muda o prompt")
	check("Q LP" in InputPromptsScript.p1_prompt_line(),
		"linha de prompts acompanha o remapeamento")
	check("[b]Q[/b]" in InputPromptsScript.p1_controls_bbcode(),
		"painel de comandos acompanha o remapeamento")
	check("LP=Q" in InputPromptsScript.buttons_prompt_line(),
		"linha de botoes dos trials acompanha")

	# --- Troca de dispositivo: fallback honesto pro binding real ---
	check(InputPromptsScript.note_event(_joy(JOY_BUTTON_A)),
		"botao de controle muda o ultimo dispositivo")
	check(InputPromptsScript.last_device() == "joy", "ultimo dispositivo e controle")
	check(InputPromptsScript.prompt_for("p1_punch_light") == "Teclado: Q",
		"sem binding de controle, prompt mostra o de teclado com prefixo")
	check("P1 (controle)" in InputPromptsScript.p1_prompt_line(),
		"linha rotula o dispositivo atual")
	check(not InputPromptsScript.note_event(_joy(JOY_BUTTON_B)),
		"outro botao do mesmo dispositivo nao muda nada")
	check(not InputPromptsScript.note_event(_joy(JOY_BUTTON_A, false)),
		"soltar botao nao troca o dispositivo")

	# --- Binding de controle: rotulo do botao e fallback inverso ---
	KeyBindingsScript.rebind("p1_punch_light", {"type": "joy", "code": JOY_BUTTON_X})
	check(InputPromptsScript.prompt_for("p1_punch_light") == "Botao X (2)",
		"prompt de controle mostra o botao ligado")
	check(InputPromptsScript.prompt_for("p1_punch_light", "key") == "Controle: Botao X (2)",
		"sem binding de teclado, prompt mostra o de controle com prefixo")
	check(InputPromptsScript.note_event(_key(KEY_W)),
		"tecla muda o ultimo dispositivo de volta")
	check(not InputPromptsScript.note_event(_key(KEY_W, true, true)),
		"eco de teclado nao troca o dispositivo")
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.2
	check(not InputPromptsScript.note_event(motion),
		"eixo dentro da zona morta nao troca o dispositivo")
	motion.axis_value = 0.9
	check(InputPromptsScript.note_event(motion),
		"eixo fora da zona morta troca pro controle")

	# --- Sem binding nenhum: texto explicito, nunca vazio ---
	InputMap.action_erase_events("p1_punch_light")
	check(InputPromptsScript.prompt_for("p1_punch_light") == "(sem tecla/botao)",
		"acao sem binding mostra texto explicito")
	KeyBindingsScript.restore_defaults()
	InputPromptsScript.reset_last_device()
	check(InputPromptsScript.prompt_for("p1_punch_light") == "A",
		"padrao restaurado volta o prompt")

	# --- Integracao: banner de selecao, HUD e selecao pelo binding ---
	var cfg_path: String = KeyBindingsScript.DEFAULT_PATH
	var cfg_backup := ""
	var cfg_existia := FileAccess.file_exists(cfg_path)
	if cfg_existia:
		cfg_backup = FileAccess.get_file_as_string(cfg_path)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var mm = cena.get_node("MatchManager")
	var hud = cena.get_node("FightHUD")
	KeyBindingsScript.restore_defaults()
	InputPromptsScript.reset_last_device()
	mm.prompt_device = "key"
	var banner := {"sub": ""}
	mm.banner_requested.connect(func(_t, sub, _c, _d): banner["sub"] = sub)
	KeyBindingsScript.rebind("p1_left", {"type": "key", "code": KEY_Q})
	mm._show_select_banner()
	check("Q/Seta direita escolhe" in String(banner["sub"]),
		"banner de selecao mostra o binding remapeado")
	check("H host online" in String(banner["sub"]),
		"H/J do online seguem fixos no banner")
	check(mm.note_prompt_event(_joy(JOY_BUTTON_A)),
		"MatchManager registra troca pro controle")
	check("Teclado: Q" in String(banner["sub"]),
		"banner redesenha com fallback de teclado")
	hud._refresh_prompts()
	check("P1 (controle)" in hud._prompt_label.text,
		"rodape do HUD rotula o controle")
	check("CONTROLES P1 (controle)" in hud._controls_text("joy"),
		"painel F2 rotula o controle")
	# Selecao pelo botao ligado a esquerda/direita.
	KeyBindingsScript.rebind("p1_left", {"type": "joy", "code": JOY_BUTTON_DPAD_LEFT})
	KeyBindingsScript.rebind("p1_right", {"type": "joy", "code": JOY_BUTTON_DPAD_RIGHT})
	var antes: int = mm.p1_character_index
	mm._unhandled_input(_joy(JOY_BUTTON_DPAD_RIGHT))
	check(mm.p1_character_index != antes,
		"botao ligado a direita navega na selecao")
	mm._unhandled_input(_joy(JOY_BUTTON_DPAD_LEFT))
	check(mm.p1_character_index == antes,
		"botao ligado a esquerda volta na selecao")
	check("Direcional esquerda (13)/Direcional direita (14) escolhe" in String(banner["sub"]),
		"banner mostra os botoes de direcional ligados")

	# Limpeza: padrao, dispositivo e arquivo de bindings como estavam.
	KeyBindingsScript.restore_defaults()
	InputPromptsScript.reset_last_device()
	if cfg_existia:
		var f := FileAccess.open(cfg_path, FileAccess.WRITE)
		f.store_string(cfg_backup)
		f.close()
	else:
		DirAccess.remove_absolute(cfg_path)

	print("TESTE PROMPTS DINAMICOS ", "OK" if falhas == 0 else "FALHOU",
		" (", total, " checagens, ", falhas, " falhas)")
	quit(1 if falhas > 0 else 0)
