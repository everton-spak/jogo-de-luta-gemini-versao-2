class_name StateSnapshot
extends RefCounted

# Snapshot e restauracao do estado completo da luta (determinismo
# etapa 3, ideia do DARKLINGS aprovada pelo Everton em 2026-12-21,
# depois das etapas 0+1 hash/replay e 2 frame data real).
#
# capture(mm) fotografa a luta num frame qualquer e devolve um
# Dictionary serializavel (so tipos simples: bool/int/float/String/
# Array/Dictionary, com tags "__type" pros compostos). restore(mm,
# snap) volta a luta pra esse frame; restaurar o mesmo snapshot
# varias vezes funciona (deep copy na captura e na restauracao, o
# snapshot nunca e mutado pela simulacao). Restaurar deve ser
# chamado entre ticks de fisica (ex.: no ponto do await
# physics_frame do harness, ou no _process do jogo), nunca dentro
# de callback de Area2D/_physics_process de um lutador.
#
# O que entra:
# - Lutadores: posicao/velocidade/on_floor/on_wall, HP, barras
#   (meter/guard/stun), facing, postura (geometria dos colliders),
#   FSM ativa (current_state de cada maquina + state_frames/tempo
#   de todos os estados), contadores/timers de TODOS os componentes
#   (golpe/relogio/charge do AttackComponent e dos estados de
#   projétil/shoryuken/joudan, hitstop, invuln das caixas, hitbox
#   ativa com dano/knockback e quem ja acertou, combo scaling,
#   cancel usados/resultado/hit-confirm, buffer/historico/charge
#   de input, movimento/pulo ativo com curvas, guard/stun combo,
#   wall splat, dodge/jump buffers, VFX RNG cosmetico) e o sprite
#   (animacao/frame/progresso/tocando-ou-pausado + conexoes
#   frame_changed/animation_finished dos estados).
# - Projeteis vivos (e mortos em animacao de impacto): recriados
#   da cena, com posicao/escala/direcao/velocidade/dono/dano/
#   hitstun/knockback/golpe de origem e hitbox.
# - MatchManager: fase, round, vitorias, timer, sequencias
#   pendentes (intro/pausa do K.O./revive, contadores da etapa 3),
#   treino (dummy gravacao/playback, trials, frame data, autoria
#   de caixas, rebinding, hot-reload), IA interna e _ko_pending.
# - IA externa (harness): passe as instancias em external_ais na
#   captura e na restauracao, na mesma ordem; entra o estado
#   inteiro, incluindo o estado do RandomNumberGenerator.
# - SimClock (frame/msec, virtual ou offset no modo normal),
#   Engine.time_scale e a fila do StrikeResolver (contatos
#   detectados ainda nao resolvidos).
#
# Como funciona: reflexao sobre as variaveis de script de cada no
# dos lutadores/MatchManager/projeteis/IA, codificando valores
# simples e referencias como caminho logico ("p1:Component/...",
# "p2:...", "mm", "proj0:..."). Variavel nova de componente entra
# no snapshot automaticamente; referencia pra no fora da luta,
# Tween e recurso sem caminho sao ignorados (ver limites).
#
# Limites honestos (fora do snapshot):
# - Cosmetico: camera (shake/posicao), HUD/banner, ghosts/sparks
#   vivos na cena e tweens de flash/carga (mortos na restauracao
#   pra nao sobrescrever o modulate restaurado). O sprite do
#   lutador entra, entao a pose restaurada e coerente.
# - RNG global da engine: gameplay nao usa (etapa 1 isolou o
#   cosmetico); se um dia usar, precisa de gerador proprio.
# - Deferreds ja agendados que nao sao estado (ex.: start_invuln
#   deferred do throw): capture entre ticks, depois do flush de
#   deferreds do frame, como fazem harness e replay.
# - Area2D: pares ja sobrepostos no snapshot nao geram
#   area_entered de novo na restauracao (supressao por par com
#   expiracao curta no StrikeResolver); sem isso a hurtbox
#   enfileiraria o mesmo golpe duas vezes.

const VERSION := 1
const SKIP_VARS := {
	"sub_components": true, # mapa de filhos, reconstruido pela cena
	"_global_state_map": true, # idem (FSM)
	"parent_component": true, # referencia estrutural estavel
	"current_state": true, # reconstruido de current_state_name
	"_cancel": true, # cache lazy do CancelComponent
	"_box_overlay": true, # no visual da autoria de caixas
	"_ai": true, # capturado a parte (objeto, nao no da cena)
	"_original_move_data": true, # recursos originais por estado
	"_charge_multiplier": true, # getter derivado do SpecialMechanic
}

# ============================================================
# Captura
# ============================================================

static func capture(mm: MatchManager, external_ais: Array = []) -> Dictionary:
	if mm == null or mm.fighter_p1 == null or mm.fighter_p2 == null:
		return {}
	var scene_root := mm.get_parent()
	var projectiles: Array = []
	if scene_root:
		for child in scene_root.get_children():
			if child is HadoukenProjectile \
					and not child.is_queued_for_deletion():
				projectiles.append(child)
	var ctx := _build_ctx(mm, projectiles)
	var proj_snaps: Array = []
	for proj in projectiles:
		var entry := _capture_node(proj, ctx, true)
		entry["scene_path"] = proj.scene_file_path
		proj_snaps.append(entry)
	var ai_snaps: Array = []
	for ai in external_ais:
		ai_snaps.append(_capture_vars(ai, ctx) if ai else {})
	return {
		"version": VERSION,
		"clock": SimClock.capture_state(),
		"time_scale": Engine.time_scale,
		"mm": _capture_node(mm, ctx, false),
		"mm_ai": _capture_vars(mm._ai, ctx) if mm._ai else null,
		"p1": _capture_node(mm.fighter_p1, ctx, true),
		"p2": _capture_node(mm.fighter_p2, ctx, true),
		"projectiles": proj_snaps,
		"ais": ai_snaps,
		"strike_queue": _encode(StrikeResolver._queue, ctx),
		"overlaps": _capture_overlaps(ctx),
	}

# Registro ref logica <-> no, pra codificar referencias.
static func _build_ctx(mm: MatchManager, projectiles: Array) -> Dictionary:
	var by_id: Dictionary = {}
	var by_ref: Dictionary = {}
	_register_subtree(by_id, by_ref, "p1", mm.fighter_p1)
	_register_subtree(by_id, by_ref, "p2", mm.fighter_p2)
	_register(by_id, by_ref, "mm", mm)
	for i in projectiles.size():
		_register_subtree(by_id, by_ref, "proj%d" % i, projectiles[i])
	return {"by_id": by_id, "by_ref": by_ref,
		"p1": mm.fighter_p1, "p2": mm.fighter_p2, "mm": mm}

static func _register(by_id: Dictionary, by_ref: Dictionary,
		ref: String, node: Node) -> void:
	by_id[node.get_instance_id()] = ref
	by_ref[ref] = node

static func _register_subtree(by_id: Dictionary, by_ref: Dictionary,
		prefix: String, root: Node) -> void:
	_register(by_id, by_ref, prefix, root)
	_register_children(by_id, by_ref, prefix, root, root)

static func _register_children(by_id: Dictionary, by_ref: Dictionary,
		prefix: String, root: Node, node: Node) -> void:
	for child in node.get_children():
		var rel := String(root.get_path_to(child))
		_register(by_id, by_ref, prefix + ":" + rel, child)
		_register_children(by_id, by_ref, prefix, root, child)

static func _capture_node(node: Node, ctx: Dictionary,
		include_children: bool) -> Dictionary:
	var entry := {
		"vars": _capture_vars(node, ctx),
		"geometry": _capture_geometry(node),
		"connections": _capture_connections(node, ctx),
	}
	if include_children:
		var children: Dictionary = {}
		_capture_children(node, node, ctx, children)
		entry["children"] = children
	return entry

static func _capture_children(root: Node, node: Node, ctx: Dictionary,
		out: Dictionary) -> void:
	for child in node.get_children():
		out[String(root.get_path_to(child))] = {
			"vars": _capture_vars(child, ctx),
			"geometry": _capture_geometry(child),
			"connections": _capture_connections(child, ctx),
		}
		_capture_children(root, child, ctx, out)

static func _capture_vars(obj: Object, ctx: Dictionary) -> Dictionary:
	var vars: Dictionary = {}
	if obj == null:
		return vars
	for prop in obj.get_property_list():
		if not (int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if int(prop.usage) & PROPERTY_USAGE_READ_ONLY:
			continue
		var nome := String(prop.name)
		if SKIP_VARS.has(nome):
			continue
		var valor = obj.get(nome)
		# Component.fighter do proprio lutador e estrutural; o do
		# projétil (dono) e de outro lutador e precisa restaurar.
		if nome == "fighter" and valor != null \
				and (valor == ctx.get("p1") or valor == ctx.get("p2")):
			var dono = _owner_fighter(obj, ctx)
			if dono != null and valor == dono:
				continue
		var encoded = _encode(valor, ctx)
		if encoded is Dictionary and encoded.get("__type", "") == "skip":
			continue
		vars[nome] = encoded
	return vars

static func _owner_fighter(obj: Object, ctx: Dictionary):
	if obj is Node:
		var node := obj as Node
		for lado in ["p1", "p2"]:
			var fighter: Node = ctx[lado]
			if node == fighter or fighter.is_ancestor_of(node):
				return fighter
	return null

static func _capture_geometry(node: Node) -> Dictionary:
	var geo: Dictionary = {
		"process_mode": int(node.process_mode),
		"process_priority": node.process_priority,
		"process_physics_priority": node.process_physics_priority,
	}
	if node is Node2D:
		var n2 := node as Node2D
		geo["position"] = _encode(n2.position, {})
		geo["global_position"] = _encode(n2.global_position, {})
		geo["scale"] = _encode(n2.scale, {})
		geo["rotation"] = n2.rotation
		geo["visible"] = n2.visible
		geo["modulate"] = _encode(n2.modulate, {})
		geo["self_modulate"] = _encode(n2.self_modulate, {})
		geo["z_index"] = n2.z_index
	if node is CharacterBody2D:
		var body := node as CharacterBody2D
		geo["velocity"] = _encode(body.velocity, {})
		geo["collision_layer"] = body.collision_layer
		geo["collision_mask"] = body.collision_mask
		geo["motion_mode"] = int(body.motion_mode)
		geo["up_direction"] = _encode(body.up_direction, {})
		geo["floor_snap_length"] = body.floor_snap_length
		geo["floor_max_angle"] = body.floor_max_angle
		geo["safe_margin"] = body.safe_margin
		geo["on_floor"] = body.is_on_floor()
		geo["on_wall"] = body.is_on_wall()
		geo["on_ceiling"] = body.is_on_ceiling()
	if node is Area2D:
		var area := node as Area2D
		geo["monitoring"] = area.monitoring
		geo["monitorable"] = area.monitorable
		geo["collision_layer"] = area.collision_layer
		geo["collision_mask"] = area.collision_mask
		geo["priority"] = area.priority
	if node is CollisionShape2D:
		var col := node as CollisionShape2D
		geo["disabled"] = col.disabled
		geo["shape"] = _capture_shape(col.shape)
	if node is CollisionPolygon2D:
		var poly := node as CollisionPolygon2D
		geo["disabled"] = poly.disabled
		geo["polygon"] = _encode(poly.polygon, {})
	if node is AnimatedSprite2D:
		var sprite := node as AnimatedSprite2D
		geo["animation"] = String(sprite.animation)
		geo["frame"] = sprite.frame
		geo["frame_progress"] = sprite.frame_progress
		geo["playing"] = sprite.is_playing()
		geo["flip_h"] = sprite.flip_h
		geo["flip_v"] = sprite.flip_v
		geo["speed_scale"] = sprite.speed_scale
		geo["offset"] = _encode(sprite.offset, {})
		geo["centered"] = sprite.centered
	return geo

static func _capture_shape(shape: Shape2D) -> Dictionary:
	if shape == null:
		return {"kind": "none"}
	if shape is RectangleShape2D:
		return {"kind": "rect", "size": _encode(shape.size, {})}
	if shape is CircleShape2D:
		return {"kind": "circle", "radius": shape.radius}
	if shape is CapsuleShape2D:
		return {"kind": "capsule", "radius": shape.radius,
			"height": shape.height}
	if shape is SegmentShape2D:
		return {"kind": "segment", "a": _encode(shape.a, {}),
			"b": _encode(shape.b, {})}
	if shape.resource_path != "":
		return {"kind": "resource", "path": shape.resource_path}
	return {"kind": "other"}

static func _capture_connections(node: Node, ctx: Dictionary) -> Array:
	var out: Array = []
	if not (node is AnimatedSprite2D):
		return out
	for signal_name in ["frame_changed", "animation_finished"]:
		for conn in node.get_signal_connection_list(signal_name):
			var callable: Callable = conn["callable"]
			var target = callable.get_object()
			if target is Node and ctx["by_id"].has(target.get_instance_id()):
				out.append({
					"signal": signal_name,
					"target_ref": ctx["by_id"][target.get_instance_id()],
					"method": callable.get_method(),
				})
	return out

static func _capture_overlaps(ctx: Dictionary) -> Array:
	var pairs: Array = []
	var seen: Dictionary = {}
	for ref in ctx["by_ref"]:
		var node: Node = ctx["by_ref"][ref]
		if not (node is Area2D) or not (node as Area2D).monitoring:
			continue
		for other in (node as Area2D).get_overlapping_areas():
			if not ctx["by_id"].has(other.get_instance_id()):
				continue
			var other_ref: String = ctx["by_id"][other.get_instance_id()]
			var key: String = ref + "|" + other_ref \
				if ref < other_ref else other_ref + "|" + ref
			if seen.has(key):
				continue
			seen[key] = true
			pairs.append(key.split("|"))
	return pairs

# ============================================================
# Codificacao de valores (serializavel, tipos simples)
# ============================================================

static func _encode(valor, ctx: Dictionary):
	match typeof(valor):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return valor
		TYPE_STRING_NAME:
			return {"__type": "string_name", "value": String(valor)}
		TYPE_VECTOR2:
			return {"__type": "vector2", "x": valor.x, "y": valor.y}
		TYPE_VECTOR2I:
			return {"__type": "vector2i", "x": valor.x, "y": valor.y}
		TYPE_RECT2:
			return {"__type": "rect2",
				"position": _encode(valor.position, ctx),
				"size": _encode(valor.size, ctx)}
		TYPE_COLOR:
			return {"__type": "color", "r": valor.r, "g": valor.g,
				"b": valor.b, "a": valor.a}
		TYPE_ARRAY:
			var items: Array = []
			for item in valor:
				var encoded = _encode(item, ctx)
				items.append(null if encoded is Dictionary \
					and encoded.get("__type", "") == "skip" else encoded)
			return {"__type": "array", "items": items}
		TYPE_DICTIONARY:
			var entries: Array = []
			for key in valor:
				var encoded_value = _encode(valor[key], ctx)
				if encoded_value is Dictionary \
						and encoded_value.get("__type", "") == "skip":
					continue
				entries.append([_encode(key, ctx), encoded_value])
			return {"__type": "dict", "entries": entries}
		TYPE_PACKED_VECTOR2_ARRAY:
			var pts: Array = []
			for p in valor:
				pts.append(_encode(p, ctx))
			return {"__type": "packed_vector2_array", "items": pts}
		TYPE_PACKED_STRING_ARRAY:
			return {"__type": "array", "items": Array(valor)}
		TYPE_OBJECT:
			if valor is RandomNumberGenerator:
				return {"__type": "rng", "seed": valor.seed,
					"state": valor.state}
			if valor is Curve:
				return _encode_curve(valor)
			if valor is Node:
				var by_id: Dictionary = ctx.get("by_id", {})
				if by_id.has(valor.get_instance_id()):
					return {"__type": "node_ref",
						"ref": by_id[valor.get_instance_id()]}
				return {"__type": "skip"}
			if valor is Resource and valor.resource_path != "":
				return {"__type": "resource", "path": valor.resource_path}
			return {"__type": "skip"}
	return {"__type": "skip"}

static func _encode_curve(curve: Curve) -> Dictionary:
	var points: Array = []
	for i in curve.point_count:
		points.append({
			"pos": _encode(curve.get_point_position(i), {}),
			"left": _encode(curve.get_point_left_tangent(i), {}),
			"right": _encode(curve.get_point_right_tangent(i), {}),
			"left_mode": int(curve.get_point_left_mode(i)),
			"right_mode": int(curve.get_point_right_mode(i)),
		})
	return {"__type": "curve", "points": points,
		"min_domain": curve.min_domain, "max_domain": curve.max_domain,
		"min_value": curve.min_value, "max_value": curve.max_value,
		"bake_resolution": curve.bake_resolution}

static func _decode(valor, ctx: Dictionary):
	if not (valor is Dictionary) or not valor.has("__type"):
		return valor
	match String(valor["__type"]):
		"string_name":
			return StringName(String(valor["value"]))
		"vector2":
			return Vector2(float(valor["x"]), float(valor["y"]))
		"vector2i":
			return Vector2i(int(valor["x"]), int(valor["y"]))
		"rect2":
			return Rect2(_decode(valor["position"], ctx),
				_decode(valor["size"], ctx))
		"color":
			return Color(float(valor["r"]), float(valor["g"]),
				float(valor["b"]), float(valor["a"]))
		"array":
			var out: Array = []
			for item in valor["items"]:
				out.append(_decode(item, ctx))
			return out
		"dict":
			var out: Dictionary = {}
			for entry in valor["entries"]:
				out[_decode(entry[0], ctx)] = _decode(entry[1], ctx)
			return out
		"packed_vector2_array":
			var pts := PackedVector2Array()
			for item in valor["items"]:
				pts.append(_decode(item, ctx))
			return pts
		"rng":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(valor["seed"])
			rng.state = int(valor["state"])
			return rng
		"curve":
			return _decode_curve(valor, ctx)
		"node_ref":
			return ctx["by_ref"].get(String(valor["ref"]))
		"resource":
			return load(String(valor["path"]))
	return null

static func _decode_curve(data: Dictionary, ctx: Dictionary) -> Curve:
	var curve := Curve.new()
	curve.min_domain = float(data["min_domain"])
	curve.max_domain = float(data["max_domain"])
	curve.min_value = float(data["min_value"])
	curve.max_value = float(data["max_value"])
	curve.bake_resolution = int(data["bake_resolution"])
	for point in data["points"]:
		curve.add_point(_decode(point["pos"], ctx),
			_decode(point["left"], ctx), _decode(point["right"], ctx),
			int(point["left_mode"]), int(point["right_mode"]))
	return curve

# ============================================================
# Restauracao
# ============================================================

static func restore(mm: MatchManager, snap: Dictionary,
		external_ais: Array = []) -> bool:
	if mm == null or snap.is_empty() \
			or int(snap.get("version", 0)) != VERSION:
		return false
	var scene_root := mm.get_parent()
	if scene_root == null or mm.fighter_p1 == null or mm.fighter_p2 == null:
		return false

	# Pares sobrepostos antes da restauracao (refs logicas, com os
	# projéteis atuais numerados na ordem da cena): o que ja estava
	# sobreposto nao gera area_entered novo; o resto do snapshot
	# precisa de supressao.
	var proj_antes: Array = []
	for child in scene_root.get_children():
		if child is HadoukenProjectile:
			proj_antes.append(child)
	var ctx_antes := _build_ctx(mm, proj_antes)
	var overlaps_antes: Dictionary = {}
	for pair in _capture_overlaps(ctx_antes):
		overlaps_antes["|".join(pair)] = true

	# Recria os projéteis do snapshot (os atuais saem de cena ja,
	# sem esperar o queue_free, pra nao duplicar hitbox no tick).
	for proj in proj_antes:
		scene_root.remove_child(proj)
		proj.free()
	var projectiles: Array = []
	for entry in snap["projectiles"]:
		var scene_path := String(entry.get("scene_path", ""))
		if scene_path == "":
			scene_path = "res://scenes/hadouken_projectile.tscn"
		var proj = load(scene_path).instantiate()
		scene_root.add_child(proj)
		projectiles.append(proj)
	var ctx := _build_ctx(mm, projectiles)

	StrikeResolver.clear_suppressed_entries()
	StrikeResolver._queue = []
	StrikeResolver._scheduled = false

	_restore_node(mm, snap["mm"], ctx, false)
	_restore_node(mm.fighter_p1, snap["p1"], ctx, true)
	_restore_node(mm.fighter_p2, snap["p2"], ctx, true)
	for i in projectiles.size():
		_restore_node(projectiles[i], snap["projectiles"][i], ctx, true)
		# Projétil morto em animacao de impacto: religa o queue_free.
		var proj = projectiles[i]
		if bool(proj.get("_dead")) and proj.get("_anim") \
				and not proj._anim.animation_finished.is_connected(proj.queue_free):
			proj._anim.animation_finished.connect(proj.queue_free)

	# FSM: current_state reconstruido do current_state_name.
	for fighter in [mm.fighter_p1, mm.fighter_p2]:
		_rebuild_fsm_refs(fighter)
		_kill_vfx_tweens(fighter)
		_sync_body_state(fighter, snap["p1" if fighter == mm.fighter_p1 else "p2"])

	# IA interna e externas (estado + RNG).
	if snap["mm_ai"] == null:
		mm._ai = null
	else:
		if mm._ai == null:
			mm._ai = AIInputComponent.new()
		_restore_vars(mm._ai, snap["mm_ai"], ctx)
	var ai_snaps: Array = snap.get("ais", [])
	for i in mini(ai_snaps.size(), external_ais.size()):
		if external_ais[i]:
			_restore_vars(external_ais[i], ai_snaps[i], ctx)

	SimClock.restore_state(snap["clock"])
	Engine.time_scale = float(snap.get("time_scale", 1.0))

	# Contatos detectados e ainda nao resolvidos voltam pra fila.
	var queue: Array = _decode(snap["strike_queue"], ctx)
	StrikeResolver._queue = queue
	StrikeResolver._scheduled = not queue.is_empty()
	if not queue.is_empty():
		StrikeResolver.resolve_all.call_deferred()
	if mm._ko_pending:
		mm.call_deferred("_resolve_ko_round_end")

	# Supressao dos area_entered duplicados (expira em 3 frames).
	var expiry := Engine.get_physics_frames() + 3
	for pair in snap.get("overlaps", []):
		if overlaps_antes.has("|".join(pair)):
			continue
		var a: Node = ctx["by_ref"].get(String(pair[0]))
		var b: Node = ctx["by_ref"].get(String(pair[1]))
		if a is Area2D and b is Area2D:
			StrikeResolver.suppress_restore_entry(a, b, expiry)

	# HUD ressincroniza pelos sinais (banner/cosmetico fora).
	mm.phase_changed.emit(mm.Phase.keys()[int(mm.phase)])
	mm.wins_changed.emit(mm.p1_wins, mm.p2_wins)
	mm.timer_changed.emit(mm._last_displayed_sec, mm.training_mode)
	mm.training_mode_changed.emit(mm.training_mode)
	return true

static func _restore_node(node: Node, entry: Dictionary,
		ctx: Dictionary, include_children: bool) -> void:
	_restore_vars(node, entry.get("vars", {}), ctx)
	_restore_geometry(node, entry.get("geometry", {}), ctx)
	_restore_connections(node, entry.get("connections", []), ctx)
	if include_children:
		var children: Dictionary = entry.get("children", {})
		for rel in children:
			var child := node.get_node_or_null(String(rel))
			if child:
				_restore_vars(child, children[rel].get("vars", {}), ctx)
				_restore_geometry(child, children[rel].get("geometry", {}), ctx)
				_restore_connections(child,
					children[rel].get("connections", []), ctx)

static func _restore_vars(obj: Object, vars: Dictionary,
		ctx: Dictionary) -> void:
	for nome in vars:
		if not (nome in obj):
			continue
		var decoded = _decode(vars[nome], ctx)
		var atual = obj.get(nome)
		# RNG: restaura seed/state no gerador existente, pra quem
		# ja guarda referencia nao ficar com o gerador velho.
		if atual is RandomNumberGenerator and decoded is RandomNumberGenerator:
			atual.seed = decoded.seed
			atual.state = decoded.state
			continue
		obj.set(nome, decoded)

static func _restore_geometry(node: Node, geo: Dictionary,
		ctx: Dictionary) -> void:
	if geo.is_empty():
		return
	node.process_mode = int(geo.get("process_mode", node.process_mode))
	node.process_priority = int(geo.get("process_priority", 0))
	node.process_physics_priority = int(
		geo.get("process_physics_priority", 0))
	if node is Node2D:
		var n2 := node as Node2D
		n2.position = _decode(geo["position"], ctx)
		n2.scale = _decode(geo["scale"], ctx)
		n2.rotation = float(geo["rotation"])
		n2.visible = bool(geo["visible"])
		n2.modulate = _decode(geo["modulate"], ctx)
		n2.self_modulate = _decode(geo["self_modulate"], ctx)
		n2.z_index = int(geo["z_index"])
	if node is CharacterBody2D:
		var body := node as CharacterBody2D
		body.collision_layer = int(geo["collision_layer"])
		body.collision_mask = int(geo["collision_mask"])
		body.motion_mode = int(geo["motion_mode"])
		body.up_direction = _decode(geo["up_direction"], ctx)
		body.floor_snap_length = float(geo["floor_snap_length"])
		body.floor_max_angle = float(geo["floor_max_angle"])
		body.safe_margin = float(geo["safe_margin"])
		body.velocity = _decode(geo["velocity"], ctx)
	if node is Area2D:
		var area := node as Area2D
		area.collision_layer = int(geo["collision_layer"])
		area.collision_mask = int(geo["collision_mask"])
		area.priority = int(geo["priority"])
		area.monitoring = bool(geo["monitoring"])
		area.monitorable = bool(geo["monitorable"])
	if node is CollisionShape2D:
		var col := node as CollisionShape2D
		_restore_shape(col, geo.get("shape", {}), ctx)
		col.disabled = bool(geo["disabled"])
	if node is CollisionPolygon2D:
		var poly := node as CollisionPolygon2D
		poly.polygon = _decode(geo["polygon"], ctx)
		poly.disabled = bool(geo["disabled"])
	if node is AnimatedSprite2D:
		var sprite := node as AnimatedSprite2D
		sprite.speed_scale = float(geo["speed_scale"])
		sprite.flip_h = bool(geo["flip_h"])
		sprite.flip_v = bool(geo["flip_v"])
		sprite.offset = _decode(geo["offset"], ctx)
		sprite.centered = bool(geo["centered"])
		var anim := String(geo["animation"])
		if anim != "" and sprite.sprite_frames \
				and sprite.sprite_frames.has_animation(anim):
			sprite.animation = anim
		sprite.frame = int(geo["frame"])
		sprite.frame_progress = float(geo["frame_progress"])
		if bool(geo["playing"]):
			sprite.play()
			# play() pode reiniciar o frame; reaplica o fotografado.
			sprite.frame = int(geo["frame"])
			sprite.frame_progress = float(geo["frame_progress"])
		else:
			sprite.pause()
	if node is Node2D:
		(node as Node2D).reset_physics_interpolation()

static func _restore_shape(col: CollisionShape2D, data: Dictionary,
		ctx: Dictionary) -> void:
	match String(data.get("kind", "none")):
		"none":
			col.shape = null
		"rect":
			if not (col.shape is RectangleShape2D):
				col.shape = RectangleShape2D.new()
			_ensure_local_shape(col)
			col.shape.size = _decode(data["size"], ctx)
		"circle":
			if not (col.shape is CircleShape2D):
				col.shape = CircleShape2D.new()
			_ensure_local_shape(col)
			col.shape.radius = float(data["radius"])
		"capsule":
			if not (col.shape is CapsuleShape2D):
				col.shape = CapsuleShape2D.new()
			_ensure_local_shape(col)
			col.shape.radius = float(data["radius"])
			col.shape.height = float(data["height"])
		"segment":
			if not (col.shape is SegmentShape2D):
				col.shape = SegmentShape2D.new()
			_ensure_local_shape(col)
			col.shape.a = _decode(data["a"], ctx)
			col.shape.b = _decode(data["b"], ctx)
		"resource":
			col.shape = load(String(data["path"]))

static func _ensure_local_shape(col: CollisionShape2D) -> void:
	if col.shape and not col.shape.resource_local_to_scene:
		col.shape = col.shape.duplicate()
		col.shape.resource_local_to_scene = true

static func _restore_connections(node: Node, connections: Array,
		ctx: Dictionary) -> void:
	if not (node is AnimatedSprite2D):
		return
	# Desliga as conexoes atuais pros nos da luta e religa as do
	# snapshot (shoryuken/crouch HP conectam frame_changed ao
	# entrar e desconectam ao sair/pausar).
	for signal_name in ["frame_changed", "animation_finished"]:
		for conn in node.get_signal_connection_list(signal_name):
			var callable: Callable = conn["callable"]
			var target = callable.get_object()
			if target is Node and ctx["by_id"].has(target.get_instance_id()):
				node.disconnect(signal_name, callable)
	for conn in connections:
		var target: Node = ctx["by_ref"].get(String(conn["target_ref"]))
		if target and target.has_method(String(conn["method"])):
			var callable := Callable(target, String(conn["method"]))
			if not node.is_connected(String(conn["signal"]), callable):
				node.connect(String(conn["signal"]), callable)

static func _rebuild_fsm_refs(fighter: Fighter) -> void:
	var stack: Array = [fighter]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is StateMachine:
			var sm := node as StateMachine
			sm.current_state = sm.sub_components.get(
				sm.current_state_name) as State
		for child in node.get_children():
			stack.append(child)

static func _kill_vfx_tweens(fighter: Fighter) -> void:
	var vfx = fighter.get_component("VfxComponent")
	if not vfx:
		return
	for nome in ["_flash_tween", "_charge_tween"]:
		var tween = vfx.get(nome)
		if tween is Tween and tween.is_valid():
			tween.kill()
		vfx.set(nome, null)

# is_on_floor/is_on_wall sao estado interno do ultimo
# move_and_slide; se o estado atual difere do fotografado, um
# slide com velocidade zero na posicao restaurada ressincroniza
# sem mover o lutador (verificado em probe headless).
static func _sync_body_state(fighter: Fighter, entry: Dictionary) -> void:
	var geo: Dictionary = entry.get("geometry", {})
	if geo.is_empty():
		return
	var velocity := fighter.velocity
	if fighter.is_on_floor() != bool(geo.get("on_floor", false)) \
			or fighter.is_on_wall() != bool(geo.get("on_wall", false)) \
			or fighter.is_on_ceiling() != bool(geo.get("on_ceiling", false)):
		fighter.velocity = Vector2.ZERO
		fighter.move_and_slide()
	fighter.velocity = velocity
	fighter.reset_physics_interpolation()
