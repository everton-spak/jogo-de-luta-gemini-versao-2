extends SceneTree
# Rebinding de controles do P1 (F12 na selecao, ideia do Castagne):
# remapear muda a acao no InputMap, conflito troca, salva/carrega em
# ConfigFile e o padrao do project.godot volta. Usa arquivo temporario
# proprio e restaura o padrao no fim pra nao poluir os outros testes.
const KeyBindingsScript := preload("res://components/input/KeyBindings.gd")
const TEST_PATH := "user://test_key_bindings.cfg"
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- Padrao lido do project.godot ---
	var padrao: Dictionary = KeyBindingsScript.defaults()
	check(padrao.size() == 8, "8 acoes remapeaveis do P1")
	check(KeyBindingsScript.bindings_equal(padrao["p1_punch_light"],
		{"type": "key", "code": KEY_A}), "padrao LP = A")
	check(KeyBindingsScript.bindings_equal(padrao["p1_punch_heavy"],
		{"type": "key", "code": KEY_D}), "padrao HP = D")
	check(KeyBindingsScript.bindings_equal(padrao["p1_kick_light"],
		{"type": "key", "code": KEY_S}), "padrao LK = S")
	check(KeyBindingsScript.bindings_equal(padrao["p1_kick_heavy"],
		{"type": "key", "code": KEY_Z}), "padrao HK = Z")
	check(KeyBindingsScript.bindings_equal(padrao["p1_left"],
		{"type": "key", "code": KEY_LEFT}), "padrao esquerda = seta")

	# --- Remapear muda a acao efetiva ---
	var r: Dictionary = KeyBindingsScript.rebind("p1_punch_light",
		{"type": "key", "code": KEY_Q})
	check(bool(r["ok"]) and String(r["swapped_with"]) == "",
		"remapear LP pra Q sem conflito")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_punch_light"),
		{"type": "key", "code": KEY_Q}), "LP agora e Q no InputMap")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_Q
	ev.pressed = true
	check(ev.is_action("p1_punch_light"), "evento Q dispara p1_punch_light")
	var ev_a := InputEventKey.new()
	ev_a.physical_keycode = KEY_A
	ev_a.pressed = true
	check(not ev_a.is_action("p1_punch_light"), "A nao dispara mais o LP")

	# --- Conflito detectado e troca ---
	check(KeyBindingsScript.find_conflict("p1_kick_light",
		{"type": "key", "code": KEY_Q}) == "p1_punch_light",
		"conflito Q detectado no LP")
	r = KeyBindingsScript.rebind("p1_kick_light", {"type": "key", "code": KEY_Q})
	check(bool(r["ok"]) and String(r["swapped_with"]) == "p1_punch_light",
		"remapear LK pra Q troca com LP")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_kick_light"),
		{"type": "key", "code": KEY_Q}), "LK ficou com Q")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_punch_light"),
		{"type": "key", "code": KEY_S}), "LP ficou com a tecla antiga do LK (S)")

	# --- Tecla reservada nao entra ---
	r = KeyBindingsScript.rebind("p1_punch_light",
		{"type": "key", "code": KEY_F1})
	check(not bool(r["ok"]), "F1 reservada recusada")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_punch_light"),
		{"type": "key", "code": KEY_S}), "LP inalterado apos tecla reservada")
	check(KeyBindingsScript.is_reserved_key(KEY_ESCAPE), "Esc reservado")
	check(not KeyBindingsScript.is_reserved_key(KEY_Q), "Q livre")

	# --- Gamepad ---
	r = KeyBindingsScript.rebind("p1_kick_heavy", {"type": "joy", "code": 2})
	check(bool(r["ok"]), "remapear HK pra botao de gamepad")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_kick_heavy"),
		{"type": "joy", "code": 2}), "HK e o botao 2 do gamepad")
	var ev_joy := InputEventJoypadButton.new()
	ev_joy.button_index = JOY_BUTTON_X
	ev_joy.pressed = true
	check(ev_joy.is_action("p1_kick_heavy"), "botao X dispara p1_kick_heavy")
	check("Gamepad" in KeyBindingsScript.binding_name(
		{"type": "joy", "code": 2}), "nome do binding de gamepad")

	# --- Salvar / carregar ---
	check(KeyBindingsScript.save_bindings(TEST_PATH), "salva bindings")
	KeyBindingsScript.restore_defaults()
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_kick_light"),
		{"type": "key", "code": KEY_S}), "padrao restaurado antes de carregar")
	check(KeyBindingsScript.load_bindings(TEST_PATH), "carrega bindings salvos")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_kick_light"),
		{"type": "key", "code": KEY_Q}), "LK carregado como Q")
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_kick_heavy"),
		{"type": "joy", "code": 2}), "HK carregado como gamepad")
	check(not KeyBindingsScript.load_bindings("user://nao_existe.cfg"),
		"arquivo ausente nao quebra nem aplica")

	# --- Padrao volta de verdade ---
	KeyBindingsScript.restore_defaults()
	var todos_padrao := true
	for action in KeyBindingsScript.ACTIONS:
		if not KeyBindingsScript.bindings_equal(
				KeyBindingsScript.current_binding(action), padrao[action]):
			todos_padrao = false
	check(todos_padrao, "restaurar padrao volta as 8 acoes")

	# --- Integracao: painel no MatchManager (so na selecao) ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var mm = cena.get_node("MatchManager")
	mm.set_bindings_open(true)
	check(mm.bindings_open, "F12 abre painel na selecao")
	check("LP" in mm.bindings_panel_text(), "painel lista as acoes")
	mm.bindings_cursor = KeyBindingsScript.ACTIONS.find("p1_punch_light")
	mm._apply_capture({"type": "key", "code": KEY_Q})
	check(KeyBindingsScript.bindings_equal(
		KeyBindingsScript.current_binding("p1_punch_light"),
		{"type": "key", "code": KEY_Q}), "captura pelo painel remapeia LP")
	mm.set_bindings_open(false)
	check(not mm.bindings_open, "painel fecha")
	mm.confirm_selection()
	for i in 3:
		await physics_frame
	mm.set_bindings_open(true)
	check(not mm.bindings_open, "painel nao abre fora da selecao")

	# Limpeza: padrao de volta e arquivo de teste apagado. O painel salvou
	# no caminho padrao; apaga tambem pra nao afetar a proxima execucao.
	KeyBindingsScript.restore_defaults()
	DirAccess.remove_absolute(TEST_PATH)
	DirAccess.remove_absolute(KeyBindingsScript.DEFAULT_PATH)

	print("TESTE REBINDING ", "OK" if falhas == 0 else "FALHOU",
		" (", total, " checagens, ", falhas, " falhas)")
	quit(1 if falhas > 0 else 0)
