extends SceneTree

# Validador estatico dos dados de cancel (ideia da comparacao de FSMs:
# NSGo framedata e Klotho, aprovada em 2026-12-20).
#
# No padrao do validador de pacote (tools/validate_fighters.gd): so le
# dado, nao muda comportamento, gameplay nem balanceamento. Confere a
# configuracao do CancelComponent (listas whiff/block/hit/neutral,
# gatling, hit-confirm, limite de special-cancels, anti-loop, janela de
# fase), os golpes folha da cena do lutador (tier, forca, can_cancel_self
# e frames dos .tres) e os move_data_overrides de cada personagem.
#
# Limites honestos do modelo atual (documentados, nao inventados):
#   - Nao ha campo de destinos de cancel por golpe: os destinos sao
#     derivados das regras (tier/gatling/self). Se um golpe declarar
#     "cancel_targets" (etapa 2), o validador confere destino existente,
#     tier possivel e coerencia com a lista do resultado.
#   - Nao ha campo de janela de cancel em frames: a janela e por fase
#     (startup/active/recovery). Se um golpe declarar "cancel_window"
#     {start,end}, o validador confere contra a duracao declarada.
#   - Frame data real nos .tres desde a etapa 2 do determinismo
#     (2026-12-21): active+recovery zerado em golpe folha e ERRO, e a
#     variante close (anim_close) precisa de active_frames_close.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_cancel.gd
# Saida: 0 = sem erros (avisos permitidos); 1 = erros.
#
# Uso ao criar lutador novo ou excecao da etapa 2: rode antes de jogar.
# Destino inexistente, janela fora do golpe, cancel impossivel pelo
# tier e loop que o anti-loop nao cobre aparecem aqui, nao na partida.

const RESULTS := ["whiff", "block", "hit", "neutral"]
const CATEGORIES := ["tier", "gatling", "self", "special"]
const TIER_SPECIAL := 3
const PLAYER_SCENE := "res://scenes/player.tscn"
const CHARACTERS_DIR := "res://data/characters"

# ---------- logica pura (testavel sem filesystem) ----------

# config: listas e interruptores do CancelComponent.
# moves: Array de Dictionary {name,tier,strength,can_cancel_self,
#   startup_frames,active_frames,recovery_frames[,cancel_targets]
#   [,cancel_window]}. cancel_targets: resultado -> Array de nomes.
# overrides: Array de {character,state,path,exists}.
static func validate_data(config: Dictionary, moves: Array,
		overrides: Array = []) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var notes: Array = []
	var lists: Dictionary = config.get("cancel_lists_by_result", {})
	var enable_gatling := bool(config.get("enable_gatling", false))
	var require_hit := bool(config.get("require_hit_to_special_cancel", false))
	var block_reused := bool(config.get("block_reused_moves_in_sequence", true))
	var gatling: Dictionary = config.get("gatling", {"light": ["light"], "heavy": []})

	# --- Listas por resultado ---
	for result in RESULTS:
		if not lists.has(result):
			errors.append("lista de cancel ausente para resultado: %s" % result)
	for result in lists.keys():
		if not RESULTS.has(String(result)):
			errors.append("resultado de contato desconhecido na lista: %s" % String(result))
			continue
		var rules = lists[result]
		if typeof(rules) != TYPE_ARRAY:
			errors.append("lista %s nao e uma lista de categorias" % String(result))
			continue
		if rules.is_empty():
			warnings.append("lista %s vazia: nenhum cancel sai neste resultado"
				% String(result))
		var seen: Dictionary = {}
		for rule in rules:
			var category := String(rule)
			if not CATEGORIES.has(category):
				errors.append("lista %s tem categoria desconhecida: %s"
					% [String(result), category])
			if seen.has(category):
				warnings.append("lista %s repete categoria: %s"
					% [String(result), category])
			seen[category] = true
	if lists.has("whiff") and typeof(lists["whiff"]) == TYPE_ARRAY \
			and "special" in lists["whiff"] and require_hit:
		errors.append("lista whiff libera special com hit-confirm exigido: "
			+ "special nunca sairia no whiff (inconsistente)")
	if not enable_gatling:
		for result in RESULTS:
			if typeof(lists.get(result)) == TYPE_ARRAY \
					and "gatling" in lists[result]:
				warnings.append("lista %s libera gatling mas enable_gatling "
					% result + "esta desligado")
				break
	if not bool(config.get("allow_cancel_in_startup", true)) \
			and not bool(config.get("allow_cancel_in_active", true)) \
			and not bool(config.get("allow_cancel_in_recovery", true)):
		errors.append("janela de cancel fechada nas tres fases: "
			+ "nenhum cancel dentro de golpe e possivel")
	if int(config.get("max_special_cancels_per_combo", 0)) < 0:
		errors.append("max_special_cancels_per_combo negativo")

	# --- Golpes ---
	var by_name: Dictionary = {}
	for move in moves:
		if typeof(move) != TYPE_DICTIONARY:
			errors.append("golpe invalido (nao e um objeto)")
			continue
		var move_name := String(move.get("name", "")).strip_edges()
		if move_name.is_empty():
			errors.append("golpe sem nome")
			continue
		if by_name.has(move_name):
			errors.append("golpe duplicado: %s" % move_name)
		by_name[move_name] = move
		var tier := int(move.get("tier", -1))
		if tier < 1 or tier > 4:
			errors.append("%s: tier fora de 1..4: %d" % [move_name, tier])
		var startup := int(move.get("startup_frames", 0))
		var active := int(move.get("active_frames", 0))
		var recovery := int(move.get("recovery_frames", 0))
		if startup < 0 or active < 0 or recovery < 0:
			errors.append("%s: frames negativos (startup %d, active %d, "
				% [move_name, startup, active] + "recovery %d)" % recovery)
		if startup == 0:
			warnings.append("%s: startup_frames zerado" % move_name)
		if active + recovery == 0:
			errors.append("%s: active+recovery zerados (sem frame data "
				% move_name + "real no .tres; etapa 2)")
		if String(move.get("anim_close", "")) != "" \
				and int(move.get("active_frames_close", 0)) <= 0:
			errors.append("%s: variante close sem active_frames_close"
				% move_name)
		if int(move.get("active_frames_close", 0)) < 0 \
				or int(move.get("recovery_frames_close", 0)) < 0:
			errors.append("%s: frames da variante close negativos"
				% move_name)
		# Janela explicita (etapa 2): confere contra a duracao declarada.
		if move.has("cancel_window"):
			var window = move["cancel_window"]
			if typeof(window) != TYPE_DICTIONARY:
				errors.append("%s: cancel_window invalida" % move_name)
			else:
				var start := int(window.get("start", -1))
				var end := int(window.get("end", -1))
				var total := startup + active + recovery
				if start < 0 or end < start:
					errors.append("%s: janela de cancel invalida (%d..%d)"
						% [move_name, start, end])
				elif total > 0 and end > total:
					errors.append("%s: janela de cancel fora do golpe "
						% move_name + "(%d..%d, duracao declarada %d)"
						% [start, end, total])

	# --- Destinos declarados (etapa 2) ---
	for move in moves:
		if typeof(move) != TYPE_DICTIONARY or not move.has("cancel_targets"):
			continue
		var move_name := String(move.get("name", ""))
		var targets = move["cancel_targets"]
		if typeof(targets) != TYPE_DICTIONARY:
			errors.append("%s: cancel_targets invalido" % move_name)
			continue
		for result in targets.keys():
			if not RESULTS.has(String(result)):
				errors.append("%s: cancel_targets com resultado desconhecido: %s"
					% [move_name, String(result)])
				continue
			var rules: Array = lists.get(result, []) \
				if typeof(lists.get(result)) == TYPE_ARRAY else []
			for target_name in targets[result]:
				var target := String(target_name)
				if not by_name.has(target):
					errors.append("%s: destino de cancel inexistente (%s): %s"
						% [move_name, String(result), target])
					continue
				if not _edge_legal(move, by_name[target], rules,
						enable_gatling, gatling):
					errors.append("%s -> %s (%s): cancel impossivel pelo "
						% [move_name, target, String(result)]
						+ "tier/regras da lista")
				if require_hit and String(result) == "whiff" \
						and int(by_name[target].get("tier", 0)) >= TIER_SPECIAL:
					errors.append("%s -> %s (whiff): special com hit-confirm "
						% [move_name, target] + "exigido nunca sairia no whiff")

	# --- Grafo derivado e loops ---
	var edges := _derived_edges(config, moves, by_name)
	for move_name in edges.keys():
		if edges[move_name].is_empty() and int(by_name[move_name].get("tier", 0)) < 4:
			warnings.append("%s: nenhum cancel de saida derivado das regras"
				% move_name)
	var cycles := _find_cycles(edges)
	for cycle in cycles:
		var is_self_loop: bool = cycle.size() == 1
		if is_self_loop and bool(by_name[cycle[0]].get("can_cancel_self", false)):
			# Self-cancel permitido e rapid-fire intencional; o anti-loop
			# nao cobre porque a excecao e justamente repetir o mesmo.
			warnings.append("loop de self-cancel (rapid fire) nao coberto "
				+ "pelo anti-loop: %s" % String(cycle[0]))
		elif not block_reused:
			errors.append("loop de gatling nao coberto (anti-loop desligado): "
				+ " -> ".join(cycle))
	if not cycles.is_empty() and block_reused:
		notes.append("ciclos entre golpes distintos sao cobertos pela lista "
			+ "de golpes ja usados (anti-loop ligado)")

	# --- Overrides por personagem ---
	for entry in overrides:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("override de personagem invalido")
			continue
		var label := "%s/%s" % [String(entry.get("character", "?")),
			String(entry.get("state", "?"))]
		if not by_name.has(String(entry.get("state", ""))):
			errors.append("%s: override aponta estado inexistente" % label)
		if not bool(entry.get("exists", false)):
			errors.append("%s: override aponta arquivo inexistente: %s"
				% [label, String(entry.get("path", ""))])
		elif entry.has("active_frames") \
				and int(entry.get("active_frames", 0)) \
				+ int(entry.get("recovery_frames", 0)) == 0:
			errors.append("%s: override sem frame data real "
				% label + "(active+recovery zerados)")

	# --- Notas de limite do modelo ---
	if not moves.any(func(m): return typeof(m) == TYPE_DICTIONARY \
			and m.has("cancel_targets")):
		notes.append("sem destinos de cancel declarados por golpe: destinos "
			+ "derivados das regras tier/gatling/self")
	return {"errors": errors, "warnings": warnings, "notes": notes,
		"moves": by_name.keys(), "cycles": cycles}

# Aresta legal pelas regras de um resultado (mesma politica do
# CancelComponent, sem estado de partida).
static func _edge_legal(from: Dictionary, to: Dictionary, rules: Array,
		enable_gatling: bool, gatling: Dictionary) -> bool:
	if "tier" in rules and int(to.get("tier", 0)) > int(from.get("tier", 0)):
		return true
	if "gatling" in rules and enable_gatling \
			and int(from.get("tier", 0)) in [1, 2] \
			and int(to.get("tier", 0)) in [1, 2]:
		var from_strength := String(from.get("strength", ""))
		var allowed: Array = gatling.get(from_strength, []) \
			if typeof(gatling.get(from_strength)) == TYPE_ARRAY else []
		if String(to.get("strength", "")) in allowed:
			return true
	if "self" in rules and String(to.get("name", "")) == String(from.get("name", "")) \
			and bool(from.get("can_cancel_self", false)):
		return true
	return false

static func _derived_edges(config: Dictionary, moves: Array,
		by_name: Dictionary) -> Dictionary:
	var lists: Dictionary = config.get("cancel_lists_by_result", {})
	var enable_gatling := bool(config.get("enable_gatling", false))
	var gatling: Dictionary = config.get("gatling", {"light": ["light"], "heavy": []})
	var edges: Dictionary = {}
	for move in moves:
		if typeof(move) != TYPE_DICTIONARY:
			continue
		var move_name := String(move.get("name", ""))
		if move_name.is_empty() or not by_name.has(move_name):
			continue
		var targets: Array = []
		# Destinos declarados mandam; sem declaracao, deriva das regras
		# em qualquer resultado de contato dentro de golpe.
		if move.has("cancel_targets") \
				and typeof(move["cancel_targets"]) == TYPE_DICTIONARY:
			for result in move["cancel_targets"].keys():
				for target in move["cancel_targets"][result]:
					if by_name.has(String(target)) \
							and not targets.has(String(target)):
						targets.append(String(target))
		else:
			for result in ["whiff", "block", "hit"]:
				var rules: Array = lists.get(result, []) \
					if typeof(lists.get(result)) == TYPE_ARRAY else []
				for other in moves:
					if typeof(other) != TYPE_DICTIONARY:
						continue
					var other_name := String(other.get("name", ""))
					if other_name.is_empty() or targets.has(other_name):
						continue
					if _edge_legal(move, other, rules, enable_gatling, gatling):
						targets.append(other_name)
		targets.sort()
		edges[move_name] = targets
	return edges

# Ciclos simples do grafo (DFS), cada um uma vez, normalizado pelo menor
# nome. Self-loop entra como ciclo de um golpe.
static func _find_cycles(edges: Dictionary) -> Array:
	var found: Dictionary = {}
	var names: Array = edges.keys()
	names.sort()
	for start in names:
		_dfs_cycles(start, start, edges, [start], found)
	var cycles: Array = found.values()
	cycles.sort_custom(func(a, b): return " -> ".join(a) < " -> ".join(b))
	return cycles

static func _dfs_cycles(start: String, current: String, edges: Dictionary,
		path: Array, found: Dictionary) -> void:
	for next in edges.get(current, []):
		var target := String(next)
		if target == start:
			var cycle: Array = path.duplicate()
			# Normaliza: comeca no menor nome do ciclo.
			var smallest := 0
			for i in cycle.size():
				if String(cycle[i]) < String(cycle[smallest]):
					smallest = i
			var normalized: Array = []
			for i in cycle.size():
				normalized.append(cycle[(smallest + i) % cycle.size()])
			found[" -> ".join(normalized)] = normalized
		elif not path.has(target) and target > start:
			# So expande nomes maiores que o inicio: cada ciclo simples
			# e achado uma vez, a partir do seu menor nome.
			path.append(target)
			_dfs_cycles(start, target, edges, path, found)
			path.pop_back()

static func format_report(result: Dictionary) -> String:
	var lines: Array = []
	lines.append("VALIDADOR ESTATICO DE CANCEL")
	lines.append("golpes conferidos: %d" % result.get("moves", []).size())
	var errors: Array = result.get("errors", [])
	var warnings: Array = result.get("warnings", [])
	var notes: Array = result.get("notes", [])
	lines.append("ERROS (%d):" % errors.size())
	for e in errors:
		lines.append("  [ERRO] " + String(e))
	lines.append("AVISOS (%d):" % warnings.size())
	for w in warnings:
		lines.append("  [AVISO] " + String(w))
	lines.append("NOTAS (%d):" % notes.size())
	for n in notes:
		lines.append("  [NOTA] " + String(n))
	if errors.is_empty():
		lines.append("RESULTADO: dados de cancel validos.")
	else:
		lines.append("RESULTADO: dados de cancel INVALIDOS, corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func _collect_moves(node: Node, moves: Array) -> void:
	for child in node.get_children():
		_collect_moves(child, moves)
	# Golpe folha: estado com tier de ataque e sem estado filho.
	if not ("cancel_tier_dim" in node):
		return
	var tier := int(node.get("cancel_tier_dim"))
	if tier == 0:
		# A maioria dos estados seta o tier no _ready; sem entrar na
		# arvore, le a atribuicao do script (validacao estatica mesmo).
		tier = _script_int_assignment(node, "cancel_tier_dim")
	if tier < 1 or tier > 4:
		return
	for child in node.get_children():
		if "cancel_tier_dim" in child:
			return
	var move_data = node.get("move_data") if "move_data" in node else null
	var can_self := bool(node.get("can_cancel_self")) \
		if "can_cancel_self" in node else false
	var startup := int(node.get("startup_frames")) \
		if "startup_frames" in node else 0
	var active := int(node.get("active_frames")) \
		if "active_frames" in node else 0
	var recovery := int(node.get("recovery_frames")) \
		if "recovery_frames" in node else 0
	var anim_close := ""
	var active_close := 0
	var recovery_close := 0
	if move_data != null:
		can_self = bool(move_data.get("can_cancel_self"))
		startup = int(move_data.get("startup_frames"))
		active = int(move_data.get("active_frames"))
		recovery = int(move_data.get("recovery_frames"))
		anim_close = String(move_data.get("anim_close"))
		active_close = int(move_data.get("active_frames_close"))
		recovery_close = int(move_data.get("recovery_frames_close"))
	elif "anim_close" in node:
		anim_close = String(node.get("anim_close"))
		active_close = int(node.get("active_frames_close"))
		recovery_close = int(node.get("recovery_frames_close"))
	var strength := String(node.get("strength_dim")) \
		if "strength_dim" in node else ""
	if strength == "" or strength == "any":
		strength = _script_string_assignment(node, "strength_dim")
	moves.append({
		"name": String(node.name),
		"tier": tier,
		"strength": strength,
		"can_cancel_self": can_self,
		"startup_frames": startup,
		"active_frames": active,
		"recovery_frames": recovery,
		"anim_close": anim_close,
		"active_frames_close": active_close,
		"recovery_frames_close": recovery_close,
		"move_data_path": String(move_data.resource_path) \
			if move_data != null else "",
	})

static func _script_source(node: Node) -> String:
	var script = node.get_script()
	if script == null or String(script.resource_path).is_empty():
		return ""
	return FileAccess.get_file_as_string(String(script.resource_path))

static func _script_int_assignment(node: Node, field: String) -> int:
	var regex := RegEx.new()
	if regex.compile("(?m)^\\s*" + field + "\\s*=\\s*(-?\\d+)") != OK:
		return 0
	var found := regex.search(_script_source(node))
	return int(found.get_string(1)) if found != null else 0

static func _script_string_assignment(node: Node, field: String) -> String:
	var regex := RegEx.new()
	if regex.compile("(?m)^\\s*" + field + "\\s*=\\s*\"([^\"]*)\"") != OK:
		return ""
	var found := regex.search(_script_source(node))
	return found.get_string(1) if found != null else ""

static func _find_cancel(node: Node) -> Node:
	if node.name == "CancelComponent":
		return node
	for child in node.get_children():
		var found := _find_cancel(child)
		if found != null:
			return found
	return null

static func _collect_overrides() -> Array:
	var overrides: Array = []
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir == null:
		return overrides
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if not file_name.ends_with(".tres"):
			continue
		var data = load(CHARACTERS_DIR + "/" + file_name)
		if data == null or data.get("move_data_overrides") == null:
			continue
		for state_name in data.move_data_overrides.keys():
			var path := String(data.move_data_overrides[state_name])
			var entry := {
				"character": String(data.character_id),
				"state": String(state_name),
				"path": path,
				"exists": FileAccess.file_exists(path),
			}
			if entry["exists"]:
				var md = load(path)
				if md != null:
					entry["active_frames"] = int(md.get("active_frames"))
					entry["recovery_frames"] = int(md.get("recovery_frames"))
			overrides.append(entry)
	return overrides

static func validate_project() -> Dictionary:
	var scene = load(PLAYER_SCENE)
	if scene == null:
		return {"errors": ["cena do lutador nao carregou: " + PLAYER_SCENE],
			"warnings": [], "notes": [], "moves": [], "cycles": []}
	var player = scene.instantiate()
	var cancel := _find_cancel(player)
	if cancel == null:
		player.free()
		return {"errors": ["CancelComponent nao encontrado na cena do lutador"],
			"warnings": [], "notes": [], "moves": [], "cycles": []}
	var config := {
		"cancel_lists_by_result": cancel.get("cancel_lists_by_result"),
		"enable_gatling": bool(cancel.get("enable_gatling")),
		"require_hit_to_special_cancel":
			bool(cancel.get("require_hit_to_special_cancel")),
		"max_special_cancels_per_combo":
			int(cancel.get("max_special_cancels_per_combo")),
		"block_reused_moves_in_sequence":
			bool(cancel.get("block_reused_moves_in_sequence")),
		"allow_cancel_in_startup": bool(cancel.get("allow_cancel_in_startup")),
		"allow_cancel_in_active": bool(cancel.get("allow_cancel_in_active")),
		"allow_cancel_in_recovery": bool(cancel.get("allow_cancel_in_recovery")),
		"gatling": {"light": ["light"], "heavy": []},
	}
	var moves: Array = []
	_collect_moves(player, moves)
	player.free()
	moves.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))
	return validate_data(config, moves, _collect_overrides())

func _init() -> void:
	if OS.get_cmdline_user_args().has("--from-test"):
		return
	var result := validate_project()
	print(format_report(result))
	quit(1 if not result["errors"].is_empty() else 0)
