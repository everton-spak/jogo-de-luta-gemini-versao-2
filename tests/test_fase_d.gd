extends SceneTree
# Fase D: dados dos golpes vêm dos .tres em data/moves/.
func _init() -> void:
	var falhas := 0
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await process_frame
	var p1 = cena.get_node("Player1")
	var lp = p1.find_child("StandLightPunch", true, false)
	var checks = [
		[lp != null, "StandLightPunch existe"],
		[lp.move_data != null, "move_data setado"],
		[lp.damage == 45, "damage do .tres aplicado (45)"],
		[lp.anim_close == "lp_close", "anim_close do .tres"],
		[lp.can_cancel_self, "can_cancel_self do .tres"],
	]
	for c in checks:
		print(("[OK] " if c[0] else "[FALHA] ") + c[1])
		if not c[0]: falhas += 1
	print("Checagens: ", checks.size(), " | Falhas: ", falhas)
	print("TESTE FASE D OK" if falhas == 0 else "TESTE FASE D FALHOU")
	quit(1 if falhas else 0)
