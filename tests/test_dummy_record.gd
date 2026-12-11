extends SceneTree
# Gravacao do dummy: gravar sequencia sintetica e reproduzir os mesmos
# inputs na mesma ordem, com loop, via override do oponente.
func _init() -> void:
	var falhas := 0
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await process_frame
	var mm = cena.get_node("MatchManager")
	var inp2 = cena.get_node("Opponent").get_component("InputComponent")
	var inp1 = cena.get_node("Player1").get_component("InputComponent")
	mm.set_training_mode(true)

	# Grava 4 frames sinteticos (inclui composto LP+LK e release).
	mm.start_dummy_recording()
	var seq := [
		{"dir": Vector2(1, 0), "pressed": [], "held": [], "released": []},
		{"dir": Vector2(1, 1), "pressed": ["punch_light", "kick_light"], "held": ["punch_light", "kick_light"], "released": []},
		{"dir": Vector2(0, 1), "pressed": [], "held": ["punch_light"], "released": ["kick_light"]},
		{"dir": Vector2.ZERO, "pressed": [], "held": [], "released": ["punch_light"]},
	]
	for f in seq:
		mm.record_dummy_frame(f)
	var p1_parado: bool = inp1.override_active
	mm.stop_dummy_recording()

	# Reproduz 6 ticks: 4 da sequencia + 2 do loop.
	mm.start_dummy_playback()
	var tocados: Array = []
	for i in 6:
		var f: Dictionary = mm.playback_dummy_tick()
		tocados.append([f["dir"], (f["pressed"] as Array).duplicate(), (f["released"] as Array).duplicate()])
	# Ultimo tick aplicado no override do oponente (frame 2 do loop).
	var override_dir: Vector2 = inp2.override_direction
	var override_pressed: Array = inp2.override_just_pressed_list.duplicate()
	mm.stop_dummy_playback()

	var esperado := [
		[Vector2(1, 0), [], []],
		[Vector2(1, 1), ["punch_light", "kick_light"], []],
		[Vector2(0, 1), [], ["kick_light"]],
		[Vector2.ZERO, [], ["punch_light"]],
		[Vector2(1, 0), [], []],
		[Vector2(1, 1), ["punch_light", "kick_light"], []],
	]
	var checks = [
		[mm.dummy_record_frames.size() == 4, "gravou 4 frames"],
		[p1_parado, "Player1 parado durante a gravacao (override)"],
		[tocados == esperado, "reproduziu na mesma ordem com loop"],
		[override_dir == Vector2(1, 1), "override do oponente com a direcao do frame"],
		[override_pressed == ["punch_light", "kick_light"], "override com composto LP+LK"],
		[not inp1.override_active, "Player1 liberado apos gravar"],
		[not mm.dummy_playing and not inp2.override_active, "parar reproducao limpa override"],
	]
	# Sair do treino limpa a gravacao.
	mm.set_training_mode(false)
	checks.append([mm.dummy_record_frames.is_empty(), "sair do treino limpa a gravacao"])
	for c in checks:
		print(("[OK] " if c[0] else "[FALHA] ") + c[1])
		if not c[0]: falhas += 1
	print("Checagens: ", checks.size(), " | Falhas: ", falhas)
	print("TESTE DUMMY RECORD OK" if falhas == 0 else "TESTE DUMMY RECORD FALHOU")
	quit(1 if falhas else 0)
