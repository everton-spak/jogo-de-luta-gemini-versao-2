extends SceneTree

# Linha de comando do testador de combos existentes
# (tools/combo_tester.gd): executa as rotas do grafo de cancels
# na simulacao real e escreve o diagnostico elo a elo.
#
#   godot --headless --fixed-fps 600 --path . \
#       --script res://tools/run_combo_tester.gd -- \
#       --out=docs/testador-de-combos.md
# Sem --out imprime o relatorio. --quick reduz a amostragem
# (sem as rotas profundidade 2; so varreduras, trials e block).

const Tester := preload("res://tools/combo_tester.gd")

func _init() -> void:
	if OS.get_cmdline_user_args().has("--from-test"):
		return
	var out_path := ""
	var quick := false
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--out="):
			out_path = String(arg).substr(6)
		elif String(arg) == "--quick":
			quick = true
	var tester = Tester.new()
	root.add_child(tester)
	await tester.setup_scene(self)
	var report: Dictionary = await tester.run_sampling(quick)
	tester.teardown()
	var text := Tester.format_report(report)
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file == null:
			push_error("nao consegui escrever " + out_path)
			quit(1)
			return
		file.store_string(text + "\n")
		file.close()
		print("relatorio do testador escrito em " + out_path)
	else:
		print(text)
	quit(0)
