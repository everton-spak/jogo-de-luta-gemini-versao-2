extends SceneTree

# Grafo de cancels gerado dos dados (ideia do Framesmith, aprovada
# pelo Everton em 2026-12-31, adaptada: grafo + testador de combos
# existentes em tools/combo_tester.gd).
#
# Ferramenta somente leitura: le a configuracao do CancelComponent,
# os golpes folha da cena e os .tres (com overrides por personagem),
# e monta as rotas golpe -> golpe por resultado de contato
# (whiff/block/hit/neutral), com a categoria da regra que libera
# cada rota (tier/gatling/self) e a janela de fase. Marca rotas
# mortas (golpe sem saida no hit), golpes sem entrada por cancel e
# ciclos. Nao muda gameplay, balanceamento nem cria excecao de
# cancel: os destinos continuam derivados das regras atuais (a
# etapa 2, excecoes golpe a golpe, segue adiada por decisao do
# autor; o grafo e justamente o mapa pra decidir isso depois).
#
# Rode headless:
#   godot --headless --path . --script res://tools/combo_graph.gd
#   godot --headless --path . --script res://tools/combo_graph.gd -- \
#       --out=docs/grafo-de-cancels.md --json=docs/grafo-de-cancels.json
# Saida deterministica: mesma entrada, mesmo texto (ordenado).

const Validator := preload("res://tools/validate_cancel.gd")
const RESULTS := ["whiff", "block", "hit", "neutral"]
const PLAYER_SCENE := "res://scenes/player.tscn"
const CHARACTERS_DIR := "res://data/characters"

# ---------- logica pura (testavel sem filesystem) ----------

# Categoria que libera a aresta from->to num resultado, ou "" se a
# regra nao libera. Mesma politica do CancelComponent sem estado de
# partida (janela de fase e anti-loop sao de execucao, nao do grafo).
static func edge_category(from: Dictionary, to: Dictionary,
		rules: Array, enable_gatling: bool, gatling: Dictionary) -> String:
	if "self" in rules \
			and String(to.get("name", "")) == String(from.get("name", "")) \
			and bool(from.get("can_cancel_self", false)):
		return "self"
	if "tier" in rules and int(to.get("tier", 0)) > int(from.get("tier", 0)):
		return "tier"
	if "gatling" in rules and enable_gatling \
			and int(from.get("tier", 0)) in [1, 2] \
			and int(to.get("tier", 0)) in [1, 2]:
		var allowed: Array = gatling.get(String(from.get("strength", "")), []) \
			if typeof(gatling.get(String(from.get("strength", "")))) == TYPE_ARRAY \
			else []
		if String(to.get("strength", "")) in allowed:
			return "gatling"
	return ""

# Postura compativel pra rota ser executavel via input: do ar so
# sai golpe aereo; do chao (em pe/agachado) nao sai golpe aereo
# (sem jump-cancel declarado). O grafo por tier sozinho liberaria
# essas rotas teoricas; elas ficam marcadas executable=false.
static func posture_compatible(from_posture: String,
		to_posture: String) -> bool:
	if from_posture == "air":
		return to_posture == "air"
	if to_posture == "air":
		return false
	return true

# config: listas/interruptores do CancelComponent (+ fases).
# moves: Array de Dictionary {name,tier,strength,can_cancel_self,
#   startup_frames,active_frames,recovery_frames,...}.
# Retorna {nodes, edges:{resultado:[{from,to,category}]},
#   dead_hit:[nomes sem saida no hit], executable_counts, 
#   no_cancel_entry:[nomes sem entrada por cancel],
#   cycles:[ciclos no grafo de hit], counts:{resultado:n}}.
static func build_graph(config: Dictionary, moves: Array) -> Dictionary:
	var lists: Dictionary = config.get("cancel_lists_by_result", {})
	var enable_gatling := bool(config.get("enable_gatling", false))
	var gatling: Dictionary = config.get("gatling",
		{"light": ["light"], "heavy": []})
	var by_name: Dictionary = {}
	var nodes: Array = []
	for move in moves:
		if typeof(move) != TYPE_DICTIONARY:
			continue
		var move_name := String(move.get("name", "")).strip_edges()
		if move_name.is_empty() or by_name.has(move_name):
			continue
		by_name[move_name] = move
		nodes.append(move)
	nodes.sort_custom(func(a, b):
		return String(a["name"]) < String(b["name"]))
	var edges: Dictionary = {}
	var counts: Dictionary = {}
	for result in RESULTS:
		var rules: Array = lists.get(result, []) \
			if typeof(lists.get(result)) == TYPE_ARRAY else []
		var result_edges: Array = []
		if result == "neutral":
			# Fora de golpe (tier 0) qualquer golpe do pool abre a
			# sequencia: entrada do grafo, nao cancel.
			for move in nodes:
				result_edges.append({"from": "Neutral",
					"to": String(move["name"]), "category": "entrada",
					"executable": true})
		else:
			for from in nodes:
				for to in nodes:
					var category := edge_category(from, to, rules,
						enable_gatling, gatling)
					if category != "":
						result_edges.append({
							"from": String(from["name"]),
							"to": String(to["name"]),
							"category": category,
							"executable": posture_compatible(
								String(from.get("posture", "any")),
								String(to.get("posture", "any")))})
		result_edges.sort_custom(func(a, b):
			return String(a["from"]) + ">" + String(a["to"]) \
				< String(b["from"]) + ">" + String(b["to"]))
		edges[result] = result_edges
		counts[result] = result_edges.size()
	var has_out_hit: Dictionary = {}
	var has_in_cancel: Dictionary = {}
	var hit_adjacency: Dictionary = {}
	for move in nodes:
		hit_adjacency[String(move["name"])] = []
	for result in ["whiff", "block", "hit"]:
		for edge in edges[result]:
			has_in_cancel[String(edge["to"])] = true
			if result == "hit":
				has_out_hit[String(edge["from"])] = true
				hit_adjacency[String(edge["from"])].append(
					String(edge["to"]))
	var dead_hit: Array = []
	var no_entry: Array = []
	for move in nodes:
		var move_name := String(move["name"])
		if not has_out_hit.has(move_name):
			dead_hit.append(move_name)
		if not has_in_cancel.has(move_name):
			no_entry.append(move_name)
	var executable_counts: Dictionary = {}
	for result in RESULTS:
		var n := 0
		for edge in edges[result]:
			if bool(edge.get("executable", true)):
				n += 1
		executable_counts[result] = n
	return {
		"executable_counts": executable_counts,
		"nodes": nodes,
		"edges": edges,
		"counts": counts,
		"dead_hit": dead_hit,
		"no_cancel_entry": no_entry,
		"cycles": Validator._find_cycles(hit_adjacency),
		"phases": {
			"startup": bool(config.get("allow_cancel_in_startup", true)),
			"active": bool(config.get("allow_cancel_in_active", true)),
			"recovery": bool(config.get("allow_cancel_in_recovery", true)),
		},
	}

# Classifica o whiff de um golpe a partir das amostras de geometria
# coletadas durante a janela ativa (testador): cada amostra e
# {hit:Rect2, hurt:Rect2} em pixels de mundo. Baseado nas caixas
# reais, nao em chute:
#   muito_separado  - hitbox nunca alcancou a hurtbox no X
#                     (ficou curta, a esquerda do defensor);
#   perto_demais    - hitbox passou do defensor no X (comecou
#                     alem da hurtbox ou cruzou sem sobrepor);
#   passou_por_baixo- houve sobreposicao no X, mas a hitbox ficou
#                     acima da hurtbox (combo aereo alto demais);
#   sem_alcance_vertical - sobreposicao no X, hitbox abaixo da
#                     hurtbox (golpe baixo demais pro alvo aereo);
#   sem_ativacao - nenhuma amostra com hitbox ligada (golpe
#                     terminou/pousou antes de ativar ou spawnar).
# Retorna {motivo, folga_x, folga_y} com as menores folgas medidas
# (positiva = faltou esse tanto de pixels pra encostar).
static func classify_whiff(samples: Array) -> Dictionary:
	if samples.is_empty():
		return {"motivo": "sem_ativacao", "folga_x": 0.0,
			"folga_y": 0.0}
	var best_x_gap := INF # >0 separado, <0 passou
	var best_abs_x_gap := INF
	var x_overlap_seen := false
	var min_y_gap_above := INF # hitbox acima da hurtbox
	var min_y_gap_below := INF # hitbox abaixo da hurtbox
	for sample in samples:
		var hit: Rect2 = sample["hit"]
		var hurt: Rect2 = sample["hurt"]
		# Folga horizontal assinada: positiva se a hitbox termina
		# antes da hurtbox comecar; negativa se comeca depois que
		# a hurtbox termina (passou).
		var gap_x: float
		if hit.end.x <= hurt.position.x:
			gap_x = hurt.position.x - hit.end.x
		elif hit.position.x >= hurt.end.x:
			gap_x = -(hit.position.x - hurt.end.x)
		else:
			gap_x = 0.0
			x_overlap_seen = true
		if absf(gap_x) < best_abs_x_gap:
			best_abs_x_gap = absf(gap_x)
			best_x_gap = gap_x
		if gap_x == 0.0:
			if hit.end.y <= hurt.position.y:
				min_y_gap_above = minf(min_y_gap_above,
					hurt.position.y - hit.end.y)
			elif hit.position.y >= hurt.end.y:
				min_y_gap_below = minf(min_y_gap_below,
					hit.position.y - hurt.end.y)
	if x_overlap_seen:
		if min_y_gap_above < INF and min_y_gap_below == INF:
			return {"motivo": "passou_por_baixo", "folga_x": 0.0,
				"folga_y": min_y_gap_above}
		if min_y_gap_below < INF and min_y_gap_above == INF:
			return {"motivo": "sem_alcance_vertical", "folga_x": 0.0,
				"folga_y": min_y_gap_below}
		# Sobreposicao nos dois eixos sem contato registrado:
		# contato barrado por outra regra (invuln, nivel, etc.).
		return {"motivo": "sobreposicao_sem_contato", "folga_x": 0.0,
			"folga_y": 0.0}
	if best_x_gap > 0.0:
		return {"motivo": "muito_separado", "folga_x": best_x_gap,
			"folga_y": 0.0}
	return {"motivo": "perto_demais", "folga_x": best_x_gap,
		"folga_y": 0.0}

static func _fmt_px(value: float) -> String:
	return str(int(round(value))) + "px"

# Mapa legivel em Markdown (deterministico).
static func format_markdown(character_id: String,
		graph: Dictionary) -> String:
	var lines: Array = []
	lines.append("### Grafo de cancels — %s" % character_id)
	lines.append("")
	var phases: Dictionary = graph["phases"]
	var phase_names: Array = []
	for phase in ["startup", "active", "recovery"]:
		if bool(phases.get(phase, false)):
			phase_names.append(phase)
	lines.append("Golpes no pool: %d. Janela de cancel por fase: %s. "
		% [graph["nodes"].size(), ", ".join(phase_names)]
		+ "Rotas por resultado: whiff %d, block %d, hit %d, "
		% [int(graph["counts"]["whiff"]), int(graph["counts"]["block"]),
			int(graph["counts"]["hit"])]
		+ "entrada do neutro %d. Executaveis por postura: hit %d "
		% [int(graph["counts"]["neutral"]),
			int(graph["executable_counts"]["hit"])]
		+ "(o resto e rota teorica do tier, ex.: chao -> aereo "
		+ "sem jump-cancel).")
	lines.append("")
	lines.append("| Golpe | Tier | Forca | Startup/Active/Recovery | "
		+ "Sai no hit para |")
	lines.append("|---|---|---|---|---|")
	var out_hit: Dictionary = {}
	for edge in graph["edges"]["hit"]:
		if not out_hit.has(edge["from"]):
			out_hit[edge["from"]] = []
		out_hit[edge["from"]].append("%s (%s)"
			% [String(edge["to"]), String(edge["category"])])
	for move in graph["nodes"]:
		var move_name := String(move["name"])
		var targets: Array = out_hit.get(move_name, [])
		lines.append("| %s | %d | %s | %d/%d/%d | %s |" % [
			move_name, int(move.get("tier", 0)),
			String(move.get("strength", "")),
			int(move.get("startup_frames", 0)),
			int(move.get("active_frames", 0)),
			int(move.get("recovery_frames", 0)),
			", ".join(targets) if not targets.is_empty()
				else "— (rota morta no hit)"])
	lines.append("")
	lines.append("Rotas mortas no hit (sem cancel de saida): %s."
		% (", ".join(graph["dead_hit"])
			if not graph["dead_hit"].is_empty() else "nenhuma"))
	lines.append("Golpes sem entrada por cancel (so abrem do neutro): %s."
		% (", ".join(graph["no_cancel_entry"])
			if not graph["no_cancel_entry"].is_empty() else "nenhum"))
	if graph["cycles"].is_empty():
		lines.append("Ciclos no grafo de hit: nenhum.")
	else:
		var cycle_texts: Array = []
		for cycle in graph["cycles"]:
			cycle_texts.append(" -> ".join(cycle) + " -> "
				+ String(cycle[0]))
		lines.append("Ciclos no grafo de hit (anti-loop de golpes "
			+ "usados cobre os entre golpes distintos; self-cancel "
			+ "e rapid fire intencional): %s."
			% "; ".join(cycle_texts))
	lines.append("")
	for result in ["whiff", "block"]:
		var by_from: Dictionary = {}
		for edge in graph["edges"][result]:
			if not by_from.has(edge["from"]):
				by_from[edge["from"]] = []
			by_from[edge["from"]].append(String(edge["to"]))
		var parts: Array = []
		var from_names: Array = by_from.keys()
		from_names.sort()
		for from_name in from_names:
			parts.append("%s -> %s" % [String(from_name),
				", ".join(by_from[from_name])])
		lines.append("Rotas no %s: %s." % [result,
			"; ".join(parts) if not parts.is_empty() else "nenhuma"])
		lines.append("")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

# Config do CancelComponent + golpes base da cena, no mesmo formato
# do validador de cancel.
static func collect_base() -> Dictionary:
	var scene = load(PLAYER_SCENE)
	if scene == null:
		return {"config": {}, "moves": []}
	var player = scene.instantiate()
	var cancel := Validator._find_cancel(player)
	var config := {}
	if cancel != null:
		config = {
			"cancel_lists_by_result":
				cancel.get("cancel_lists_by_result"),
			"enable_gatling": bool(cancel.get("enable_gatling")),
			"require_hit_to_special_cancel":
				bool(cancel.get("require_hit_to_special_cancel")),
			"max_special_cancels_per_combo":
				int(cancel.get("max_special_cancels_per_combo")),
			"block_reused_moves_in_sequence":
				bool(cancel.get("block_reused_moves_in_sequence")),
			"allow_cancel_in_startup":
				bool(cancel.get("allow_cancel_in_startup")),
			"allow_cancel_in_active":
				bool(cancel.get("allow_cancel_in_active")),
			"allow_cancel_in_recovery":
				bool(cancel.get("allow_cancel_in_recovery")),
			"gatling": {"light": ["light"], "heavy": []},
		}
	var moves: Array = []
	Validator._collect_moves(player, moves)
	var postures := {}
	var stack: Array = [player]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if "stance_dim" in node:
			var posture := String(node.get("stance_dim"))
			if posture == "" or posture == "any":
				posture = Validator._script_string_assignment(
					node, "stance_dim")
			postures[String(node.name)] = posture
		for child in node.get_children():
			stack.append(child)
	for move in moves:
		move["posture"] = String(postures.get(
			String(move["name"]), "any"))
	player.free()
	return {"config": config, "moves": moves}

# Personagens do roster com pool da stance inicial e overrides
# aplicados nos dados de cada golpe (frames/caixa do .tres dele).
static func collect_characters(base_moves: Array) -> Array:
	var characters: Array = []
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir == null:
		return characters
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if not file_name.ends_with(".tres"):
			continue
		var data = load(CHARACTERS_DIR + "/" + file_name)
		if data == null or String(data.get("character_id")) == "":
			continue
		var pool: Array = []
		var stances: Dictionary = data.get("stances")
		var initial := String(data.get("initial_stance"))
		if stances.has(initial) \
				and typeof(stances[initial]) == TYPE_DICTIONARY:
			pool = stances[initial].get("moves", [])
		var overrides: Dictionary = data.get("move_data_overrides")
		var moves: Array = []
		for base in base_moves:
			var move_name := String(base["name"])
			if not pool.is_empty() and move_name not in pool:
				continue
			var move: Dictionary = base.duplicate()
			var path := String(overrides.get(move_name,
				String(base.get("move_data_path", ""))))
			move["move_data_path"] = path
			if path != "" and FileAccess.file_exists(path):
				var md = load(path)
				if md != null:
					move["can_cancel_self"] = bool(md.get("can_cancel_self"))
					move["startup_frames"] = int(md.get("startup_frames"))
					move["active_frames"] = int(md.get("active_frames"))
					move["recovery_frames"] = int(md.get("recovery_frames"))
					move["anim_close"] = String(md.get("anim_close"))
					move["active_frames_close"] = \
						int(md.get("active_frames_close"))
					move["recovery_frames_close"] = \
						int(md.get("recovery_frames_close"))
					move["hitbox_offset"] = md.get("hitbox_offset")
					move["hitbox_size"] = md.get("hitbox_size")
					move["attack_level"] = String(md.get("attack_level"))
					move["spawn_tick"] = int(md.get("spawn_tick"))
					move["damage"] = int(md.get("damage"))
			moves.append(move)
		characters.append({
			"character_id": String(data.character_id),
			"display_name": String(data.get("display_name")),
			"moves": moves,
		})
	return characters

static func collect_project() -> Dictionary:
	var base := collect_base()
	var graphs: Dictionary = {}
	for character in collect_characters(base["moves"]):
		graphs[String(character["character_id"])] = {
			"display_name": String(character["display_name"]),
			"graph": build_graph(base["config"], character["moves"]),
		}
	return {"config": base["config"], "characters": graphs}

static func format_project_markdown(project: Dictionary) -> String:
	var lines: Array = []
	lines.append("# Grafo de cancels (gerado dos .tres)")
	lines.append("")
	lines.append("Gerado por `tools/combo_graph.gd` a partir da "
		+ "configuracao do CancelComponent, dos golpes folha da cena "
		+ "e dos `.tres` com overrides por personagem. Somente "
		+ "leitura: nao muda gameplay nem cria excecao de cancel. "
		+ "Regenere com `godot --headless --path . --script "
		+ "res://tools/combo_graph.gd -- "
		+ "--out=docs/grafo-de-cancels.md "
		+ "--json=docs/grafo-de-cancels.json`.")
	lines.append("")
	var ids: Array = project["characters"].keys()
	ids.sort()
	for character_id in ids:
		lines.append(format_markdown(String(character_id),
			project["characters"][character_id]["graph"]))
	return "\n".join(lines)

static func project_to_jsonable(project: Dictionary) -> Dictionary:
	var out := {"characters": {}}
	for character_id in project["characters"].keys():
		var graph: Dictionary = \
			project["characters"][character_id]["graph"]
		var nodes: Array = []
		for move in graph["nodes"]:
			nodes.append({
				"name": String(move["name"]),
				"tier": int(move.get("tier", 0)),
				"strength": String(move.get("strength", "")),
				"can_cancel_self": bool(move.get("can_cancel_self", false)),
				"startup_frames": int(move.get("startup_frames", 0)),
				"active_frames": int(move.get("active_frames", 0)),
				"recovery_frames": int(move.get("recovery_frames", 0)),
				"posture": String(move.get("posture", "any")),
				"move_data_path": String(move.get("move_data_path", "")),
			})
		out["characters"][character_id] = {
			"nodes": nodes,
			"edges": graph["edges"],
			"counts": graph["counts"],
			"executable_counts": graph["executable_counts"],
			"dead_hit": graph["dead_hit"],
			"no_cancel_entry": graph["no_cancel_entry"],
			"cycles": graph["cycles"],
		}
	return out

func _init() -> void:
	if OS.get_cmdline_user_args().has("--from-test"):
		return
	var out_path := ""
	var json_path := ""
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--out="):
			out_path = String(arg).substr(6)
		elif String(arg).begins_with("--json="):
			json_path = String(arg).substr(7)
	var project := collect_project()
	var markdown := format_project_markdown(project)
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file == null:
			push_error("nao consegui escrever " + out_path)
			quit(1)
			return
		file.store_string(markdown + "\n")
		file.close()
		print("grafo escrito em " + out_path)
	else:
		print(markdown)
	if json_path != "":
		var file := FileAccess.open(json_path, FileAccess.WRITE)
		if file == null:
			push_error("nao consegui escrever " + json_path)
			quit(1)
			return
		file.store_string(JSON.stringify(
			project_to_jsonable(project), "\t") + "\n")
		file.close()
		print("grafo JSON escrito em " + json_path)
	quit(0)
