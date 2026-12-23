extends SceneTree
# Hot-reload: editar um .tres de move data no treino reaplica os numeros
# nos estados dos dois lutadores sem reiniciar a cena.
func _init() -> void:
	var falhas := 0
	# LP em pe: Zoner usa o compartilhado, Balanced o override Ryu.
	var caminhos := ["res://data/moves/stand_light_punch.tres",
		"res://data/moves/balanced_stand_light_punch.tres"]
	var originais := {}
	for caminho in caminhos:
		originais[caminho] = FileAccess.get_file_as_string(caminho)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	await process_frame
	var mm = cena.get_node("MatchManager")
	var lp1 = cena.get_node("Player1").find_child("StandLightPunch", true, false)
	var lp2 = cena.get_node("Opponent").find_child("StandLightPunch", true, false)
	mm.set_training_mode(true)
	var dano_antes: int = lp1.damage
	# Edita o arquivo como o editor faria ao salvar.
	for caminho in caminhos:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string(originais[caminho].replace("damage = 45", "damage = 99"))
		f.close()
	var atualizados: int = mm.reload_changed_move_data()
	# Restaura o arquivo e recarrega de volta.
	for caminho in caminhos:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string(originais[caminho])
		f.close()
	var restaurados: int = mm.reload_changed_move_data()
	var checks = [
		[dano_antes == 45, "damage inicial do .tres (45)"],
		[atualizados >= 2, "reload atualizou os dois lutadores (%d estados)" % atualizados],
		[restaurados >= 2, "reload de volta apos restaurar (%d estados)" % restaurados],
		[lp1.damage == 45 and lp2.damage == 45, "damage restaurado nos dois (45)"],
		[FileAccess.get_file_as_string(caminhos[0]) == originais[caminhos[0]] and FileAccess.get_file_as_string(caminhos[1]) == originais[caminhos[1]], "arquivos .tres restaurados intactos"],
	]
	# O valor intermediario (99) e conferido repetindo o ciclo de forma sincrona:
	for caminho in caminhos:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string(originais[caminho].replace("damage = 45", "damage = 99"))
		f.close()
	mm.reload_changed_move_data()
	checks.append([lp1.damage == 99 and lp2.damage == 99, "damage novo aplicado nos dois (99)"])
	for caminho in caminhos:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string(originais[caminho])
		f.close()
	mm.reload_changed_move_data()
	checks.append([lp1.damage == 45, "damage final de volta a 45"])
	for c in checks:
		print(("[OK] " if c[0] else "[FALHA] ") + c[1])
		if not c[0]: falhas += 1
	print("Checagens: ", checks.size(), " | Falhas: ", falhas)
	print("TESTE HOT-RELOAD OK" if falhas == 0 else "TESTE HOT-RELOAD FALHOU")
	quit(1 if falhas else 0)
