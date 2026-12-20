extends SceneTree

# CLI do harness de balanceamento IA x IA + fuzz (ideia do Iron
# Verdict). Rode headless com --fixed-fps pra simular rapido:
#
#   godot --headless --fixed-fps 60 --path . \
#     --script res://tools/run_balance.gd -- --mode=sim --matches=4 --seed=12345 --level=2 --rounds=2
#   godot --headless --fixed-fps 60 --path . \
#     --script res://tools/run_balance.gd -- --mode=matrix --matches=20 --seed=12345 --level=2 --rounds=2
#   godot --headless --fixed-fps 60 --path . \
#     --script res://tools/run_balance.gd -- --mode=fuzz --frames=36000 --seed=12345
#
# --mode=sim: round-robin CPU x CPU (balanced/zoner dos dois lados
#   e mirrors), relatorio de win rate por matchup e por personagem.
# --mode=matrix: matriz completa automatica (TOKKEN): descobre o
#   roster em data/characters/*.tres, roda todos contra todos dos
#   dois lados incl. mirrors e entrega tabela-resumo sinalizando
#   confrontos fora da faixa de equilibrio de 45-55%.
# --mode=fuzz: inputs aleatorios nos dois lutadores checando
#   invariantes; sai com codigo 1 se achar violacao.
# Mesma seed = mesma simulacao.

const BalanceSim := preload("res://tools/balance_sim.gd")

func _arg(args: Dictionary, key: String, fallback: String) -> String:
	return String(args.get(key, fallback))

func _init() -> void:
	var args: Dictionary = {}
	for raw in OS.get_cmdline_user_args():
		var parts := String(raw).trim_prefix("--").split("=", false, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	var mode := _arg(args, "mode", "sim")
	var seed_value := int(_arg(args, "seed", "12345"))

	SimClock.enable_virtual(0)
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	var sim = BalanceSim.new()
	root.add_child(sim)
	# _init do SceneTree: espera a cena entrar na arvore antes de
	# chamar metodos que usam get_tree().
	await physics_frame
	await physics_frame
	await sim.wait_frames(12)
	sim.setup(cena)

	var exit_code := 0
	if mode == "fuzz":
		var frames := int(_arg(args, "frames", "36000"))
		print("FUZZ: %d frames, seed %d" % [frames, seed_value])
		var r: Dictionary = await sim.run_fuzz(frames, seed_value)
		var violations: Array = r["violations"]
		if violations.is_empty():
			print("FUZZ OK: %d frames, 0 violacoes" % frames)
		else:
			exit_code = 1
			print("FUZZ FALHOU: %d violacao(oes) em %d frames" % [
				violations.size(), frames])
			for v in violations:
				print("  " + String(v))
	else:
		var matches := int(_arg(args, "matches", "4"))
		var level := int(_arg(args, "level", "2"))
		var rounds := int(_arg(args, "rounds", "2"))
		if mode == "matrix":
			var rm: Dictionary = await sim.run_matrix(
				matches, seed_value, level, rounds)
			print(sim.format_matrix_report(rm))
		else:
			var r: Dictionary = await sim.run_round_robin(
				matches, seed_value, level, rounds)
			print(sim.format_report(r))
	SimClock.disable_virtual()
	quit(exit_code)
