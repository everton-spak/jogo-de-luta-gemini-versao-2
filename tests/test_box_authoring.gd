extends SceneTree
# Autoria visual de hitbox/hurtbox no treino (B, ideia do Fxll3n/FightEngine):
# overlay sobre o sprite, ajuste em rascunho e gravacao so no Enter.
const BoxAuthoringScript := preload("res://components/ui/BoxAuthoring.gd")
var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	# --- Calculos puros ---
	check(BoxAuthoringScript.adjust_offset(Vector2(70, -120), Vector2(5, -3)) == Vector2(75, -123),
		"ajuste de offset soma o delta")
	check(BoxAuthoringScript.adjust_size(Vector2(45, 35), Vector2(5, 5)) == Vector2(50, 40),
		"ajuste de tamanho soma o delta")
	check(BoxAuthoringScript.adjust_size(Vector2(6, 6), Vector2(-10, -10)) == Vector2(4, 4),
		"tamanho nunca cai abaixo de 4")

	var lp = load("res://data/moves/stand_light_punch.tres")
	var fields: Dictionary = BoxAuthoringScript.variant_fields(lp, "close")
	check(fields["offset"] == "offset_close" and fields["animation"] == "lp_close",
		"variante close usa offset_close/lp_close")
	fields = BoxAuthoringScript.variant_fields(lp, "far")
	check(fields["offset"] == "offset_far" and fields["animation"] == "lp_far",
		"variante far usa offset_far/lp_far")

	# --- Gravacao em .tres temporario nao toca no real ---
	var tmp_path := "user://test_box_authoring_tmp.tres"
	var err: Error = BoxAuthoringScript.save_draft(lp, "close",
		Vector2(99, -111), Vector2(55, 44), tmp_path)
	check(err == OK, "save_draft grava copia temporaria")
	var copia = ResourceLoader.load(tmp_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(copia != null and copia.offset_close == Vector2(99, -111)
		and copia.size_close == Vector2(55, 44),
		"copia temporaria tem offset/tamanho novos")
	check(lp.offset_close == Vector2(101, -108) and lp.size_close == Vector2(42, 114),
		".tres real intacto apos gravar copia")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# --- Integracao na cena ---
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	for i in 12:
		await physics_frame
	var mm = cena.get_node("MatchManager")
	mm.set_box_authoring_enabled(true)
	check(not mm.box_authoring_enabled, "B fora do treino nao abre autoria")
	mm.set_training_mode(true)
	for i in 3:
		await physics_frame
	var antes: String = FileAccess.get_file_as_string("res://data/moves/stand_light_punch.tres")
	mm.set_box_authoring_enabled(true)
	check(mm.box_authoring_enabled, "B no treino abre autoria")
	check(Engine.time_scale == 0.0, "autoria congela o jogo pra ajustar por frame")
	check(mm._box_states.size() >= 30, "lista os golpes com .tres do P1 (%d)" % mm._box_states.size())
	check(mm.box_authoring_text().contains("AUTORIA DE CAIXAS"), "painel identifica a ferramenta")
	check(mm._box_overlay != null and mm._box_overlay.show_boxes, "overlay mostra hitbox/hurtbox")

	# Ajusta o rascunho pela mesma via das teclas, sem gravar.
	var offset_antes: Vector2 = mm._box_draft_offset
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_RIGHT
	mm._handle_box_authoring_input(ev)
	check(mm._box_draft_offset == offset_antes + Vector2(1, 0) and mm._box_dirty,
		"seta ajusta rascunho em memoria e marca nao gravado")

	# Salva copia temporaria pela ferramenta: real continua intacto.
	err = mm.save_box_authoring(tmp_path)
	copia = ResourceLoader.load(tmp_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(err == OK and copia != null, "ferramenta grava copia temporaria")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# Cancelar fecha sem gravar: arquivo real byte a byte igual.
	mm.set_box_authoring_enabled(false)
	check(not mm.box_authoring_enabled and Engine.time_scale == 1.0,
		"cancelar fecha e descongela")
	check(FileAccess.get_file_as_string("res://data/moves/stand_light_punch.tres") == antes,
		"abrir, ajustar e cancelar nao muda o .tres real")

	print("TOTAL: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
