class_name RollbackSnapshot
extends RefCounted

# Snapshot rapido pro anel de rollback (determinismo etapa 5,
# ideia do DARKLINGS aprovada pelo Everton em 2026-12-21, online
# como meta). O StateSnapshot serializavel da etapa 3 custa
# ~81 ms por captura e ~18 ms por restauracao medidos nesta
# maquina (get_property_list de 243 nos a cada captura + encode
# de 8.901 variaveis): nao cabe em 60 fps. Este aqui e o caminho
# quente, so pra dentro do processo (nunca vai pra rede/disco):
#
# - Estrutura cacheada uma vez (nos + nomes de variaveis): sem
#   get_property_list por frame.
# - So variaveis de runtime: exports sao constantes autoradas e
#   ficam fora, exceto as que o codigo muta em luta
#   (MUTABLE_EXPORTS: geometria das caixas, campos da hitbox,
#   hitbox_offset/size da variante close/far, anim_name do
#   wakeup, max_health, move_data). Se um export novo passar a
#   ser mutado em luta, ele precisa entrar nessa lista — o teste
#   de rollback (hash confirmado igual dos dois lados e igual ao
#   passo manual sem rollback) e quem pega a falta.
# - Delta contra a captura anterior: valor igual reusa a copia
#   guardada; Array/Dictionary so sao duplicados quando mudam.
#   A restauracao grava copia nova dos mutaveis, entao o snapshot
#   nunca e mutado pela simulacao.
# - Referencias (no/recurso/Curve) vao cruas; RNG vai como
#   [seed, state]; Tween vai null (cosmetico, morto na
#   restauracao como na etapa 3).
# - Geometria so dos Node2D (posicao/escala/visivel/modulate) e
#   do sprite (animacao/frame/playing/flip/offset) + conexoes
#   frame_changed/animation_finished do sprite.
# - Projeteis reconciliados por sim_id: restaurar recria os que
#   faltam, remove os que sobram e reaplica o estado dos que ja
#   existem (sem instanciar cena a toa no caminho comum).
# - Fila do StrikeResolver, overlaps do SimPhysics, SimClock,
#   time_scale e IA interna do MatchManager entram como na
#   etapa 3. detect_states NAO precisa: o snapshot do anel e
#   capturado na fronteira do frame, antes do _begin_tick, e a
#   re-simulacao recaptura do estado restaurado (igual ao tick
#   original). overlaps entra porque e o diff entre ticks.
#
# Fronteira de frame: capture() deve ser chamado entre ticks,
# depois do flush de resolucao do frame anterior (o
# RollbackSession garante). Restaurar fora disso nao e suportado.

const StateSnapshotScript := preload("res://components/game/StateSnapshot.gd")

const MUTABLE_EXPORTS := {
	"box_offset": true, "box_size": true,
	"damage": true, "hitstun_duration": true,
	"knockback_force": true, "attack_level": true,
	"is_throw": true,
	"hitbox_offset": true, "hitbox_size": true,
	"anim_name": true, "max_health": true,
	"move_data": true, "rounds_to_win": true,
}
# velocity e derivada de sim_vel (getter/setter do Fighter);
# capturar os dois brigaria na ordem de restauracao.
const EXTRA_SKIP := {"velocity": true}

var _mm: MatchManager = null
var _entries: Array = [] # {node, names, prev, geo_prev, is_sprite}
var _ai_entry: Dictionary = {}
var _names_cache: Dictionary = {} # script path -> Array[String]
var last_capture_usec: int = 0
var last_restore_usec: int = 0
var capture_count: int = 0
var capture_total_usec: int = 0
var restore_count: int = 0
var restore_total_usec: int = 0

func build(mm: MatchManager) -> void:
	_mm = mm
	_entries.clear()
	_ai_entry = {}
	_collect(mm.fighter_p1)
	_collect(mm.fighter_p2)
	_entries.append(_make_entry(mm))
	if mm._ai:
		_ai_entry = _make_entry(mm._ai)

func _collect(node: Node) -> void:
	_entries.append(_make_entry(node))
	for child in node.get_children():
		_collect(child)

func _make_entry(obj: Object) -> Dictionary:
	return {
		"node": obj,
		"names": _var_names(obj),
		"prev": [],
		"geo_prev": [],
		"is_sprite": obj is AnimatedSprite2D,
		"is_node2d": obj is Node2D,
	}

func _var_names(obj: Object) -> Array:
	var script = obj.get_script()
	var key := ""
	if script:
		key = script.resource_path
		if key != "" and _names_cache.has(key):
			return _names_cache[key]
	var names: Array = []
	for prop in obj.get_property_list():
		var usage := int(prop.usage)
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if usage & PROPERTY_USAGE_READ_ONLY:
			continue
		var nome := String(prop.name)
		if StateSnapshotScript.SKIP_VARS.has(nome) or EXTRA_SKIP.has(nome):
			continue
		if (usage & PROPERTY_USAGE_EDITOR) and not MUTABLE_EXPORTS.has(nome):
			continue
		names.append(StringName(nome))
	if key != "":
		_names_cache[key] = names
	return names

# ============================================================
# Captura
# ============================================================

func capture() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	if _mm._ai and _ai_entry.is_empty():
		_ai_entry = _make_entry(_mm._ai)
	var values: Array = []
	values.resize(_entries.size())
	var geos: Array = []
	geos.resize(_entries.size())
	var conns: Array = []
	conns.resize(_entries.size())
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		values[i] = _capture_values(entry)
		if entry["is_node2d"]:
			geos[i] = _capture_geo(entry)
		if entry["is_sprite"]:
			conns[i] = _capture_conns(entry["node"])
	var projectiles: Array = []
	var scene_root := _mm.get_parent()
	if scene_root:
		for child in scene_root.get_children():
			if child is HadoukenProjectile and not child.is_queued_for_deletion():
				projectiles.append(_capture_projectile(child))
	var sim := _sim_physics()
	var snap := {
		"values": values,
		"geos": geos,
		"conns": conns,
		"ai_values": _capture_values(_ai_entry) if not _ai_entry.is_empty() else null,
		"projectiles": projectiles,
		"clock": SimClock.capture_state(),
		"time_scale": Engine.time_scale,
		"strike_queue": StrikeResolver._queue.duplicate(true),
		"overlaps": sim.overlaps.duplicate() if sim else {},
	}
	last_capture_usec = Time.get_ticks_usec() - t0
	capture_count += 1
	capture_total_usec += last_capture_usec
	return snap

func _capture_values(entry: Dictionary) -> Array:
	var obj: Object = entry["node"]
	var names: Array = entry["names"]
	var prev: Array = entry["prev"]
	var out: Array = []
	out.resize(names.size())
	var tem_prev := prev.size() == names.size()
	for i in names.size():
		var v = obj.get(names[i])
		if tem_prev:
			var guardado = prev[i]
			# Caminho comum inline (primitivo/referencia igual):
			# chamada de funcao por variavel custava caro.
			if not (v is RandomNumberGenerator) and not (v is Tween) \
					and v == guardado:
				out[i] = guardado
				continue
			if _stored_equals(v, guardado):
				out[i] = guardado
				continue
		out[i] = _store(v)
	entry["prev"] = out
	return out

func _store(v):
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	if v is RandomNumberGenerator:
		return {"__rng": [v.seed, v.state]}
	if v is Tween:
		return null
	return v

func _stored_equals(v, stored) -> bool:
	if v is RandomNumberGenerator:
		return stored is Dictionary and stored.has("__rng") \
			and int(stored["__rng"][0]) == v.seed \
			and int(stored["__rng"][1]) == v.state
	if v is Tween:
		return stored == null
	return v == stored

func _capture_geo(entry: Dictionary) -> Array:
	var n2 := entry["node"] as Node2D
	var geo: Array = [n2.position, n2.scale, n2.rotation, n2.visible,
		n2.modulate, n2.self_modulate, n2.z_index]
	if entry["is_sprite"]:
		var sprite := n2 as AnimatedSprite2D
		geo.append_array([String(sprite.animation), sprite.frame,
			sprite.frame_progress, sprite.is_playing(), sprite.flip_h,
			sprite.flip_v, sprite.speed_scale, sprite.offset,
			sprite.centered])
	var prev: Array = entry["geo_prev"]
	if prev.size() == geo.size() and prev == geo:
		return prev
	entry["geo_prev"] = geo
	return geo

func _capture_conns(sprite: AnimatedSprite2D) -> Array:
	var out: Array = []
	for signal_name in ["frame_changed", "animation_finished"]:
		for conn in sprite.get_signal_connection_list(signal_name):
			var callable: Callable = conn["callable"]
			var target = callable.get_object()
			# So conexoes pra dentro da luta (estados/componentes);
			# a do AnimatedSpriteComponent tambem entra e volta.
			if target is Node and _is_in_fight(target):
				out.append([signal_name, target, callable.get_method()])
	return out

func _is_in_fight(node: Node) -> bool:
	for root_node in [_mm.fighter_p1, _mm.fighter_p2, _mm]:
		if node == root_node or (root_node and root_node.is_ancestor_of(node)):
			return true
	return false

func _capture_projectile(proj: Node) -> Dictionary:
	var nodes: Array = []
	_capture_proj_node(proj, proj, nodes)
	return {
		"sim_id": int(proj.get("sim_id")),
		"scene_path": proj.scene_file_path,
		"nodes": nodes,
	}

func _capture_proj_node(root_node: Node, node: Node, out: Array) -> void:
	var entry := _make_entry(node)
	out.append({
		"rel": String(root_node.get_path_to(node)),
		"names": entry["names"],
		"values": _capture_values(entry),
		"geo": _capture_geo(entry) if entry["is_node2d"] else [],
		"is_sprite": entry["is_sprite"],
		"conns": _capture_conns(node) if entry["is_sprite"] else [],
	})
	for child in node.get_children():
		_capture_proj_node(root_node, child, out)

# ============================================================
# Restauracao
# ============================================================

func restore(snap: Dictionary) -> bool:
	if snap.is_empty():
		return false
	var t0 := Time.get_ticks_usec()
	var scene_root := _mm.get_parent()
	# Projeteis: reconcilia por sim_id antes de restaurar vars
	# (referencias cruas pros lutadores continuam validas).
	var wanted: Dictionary = {}
	for entry in snap["projectiles"]:
		wanted[int(entry["sim_id"])] = entry
	var existing: Dictionary = {}
	if scene_root:
		for child in scene_root.get_children():
			if child is HadoukenProjectile:
				# queue_free nao tem cancelamento: projetil marcado
				# pra delecao (reset de round) e recriado do zero se
				# o snapshot ainda o quer vivo.
				if wanted.has(int(child.get("sim_id"))) \
						and not child.is_queued_for_deletion():
					existing[int(child.get("sim_id"))] = child
				else:
					scene_root.remove_child(child)
					child.free()
	for sim_id in wanted:
		if not existing.has(sim_id):
			var entry: Dictionary = wanted[sim_id]
			var path := String(entry["scene_path"])
			if path == "":
				path = "res://scenes/hadouken_projectile.tscn"
			var proj = load(path).instantiate()
			scene_root.add_child(proj)
			existing[sim_id] = proj
	# Vars + geometria + conexoes dos lutadores/MatchManager.
	var values: Array = snap["values"]
	var geos: Array = snap["geos"]
	var conns: Array = snap["conns"]
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		_restore_values(entry["node"], entry["names"], values[i])
		entry["prev"] = values[i]
		if entry["is_node2d"] and geos[i] is Array and not (geos[i] as Array).is_empty():
			_restore_geo(entry["node"], geos[i], entry["is_sprite"])
			entry["geo_prev"] = geos[i]
		if entry["is_sprite"]:
			_restore_conns(entry["node"], conns[i])
	# IA interna.
	if snap["ai_values"] != null:
		if _mm._ai == null:
			_mm._ai = AIInputComponent.new()
		if _ai_entry.is_empty():
			_ai_entry = _make_entry(_mm._ai)
		_ai_entry["node"] = _mm._ai
		_restore_values(_mm._ai, _ai_entry["names"], snap["ai_values"])
		_ai_entry["prev"] = snap["ai_values"]
	elif _mm._ai != null:
		_mm._ai = null
		_ai_entry = {}
	# Projeteis restaurados.
	for sim_id in wanted:
		var proj: Node = existing[sim_id]
		for node_entry in wanted[sim_id]["nodes"]:
			var rel := String(node_entry["rel"])
			var node: Node = proj if rel == "." else proj.get_node_or_null(rel)
			if node == null:
				continue
			_restore_values(node, node_entry["names"], node_entry["values"])
			if node is Node2D and not (node_entry["geo"] as Array).is_empty():
				_restore_geo(node, node_entry["geo"], node_entry["is_sprite"])
			if node_entry["is_sprite"]:
				_restore_conns(node, node_entry["conns"])
		if bool(proj.get("_dead")) and proj.get("_anim") \
				and not proj._anim.animation_finished.is_connected(proj.queue_free):
			proj._anim.animation_finished.connect(proj.queue_free)
		proj.sync_node_from_sim()
	# FSM: current_state reconstruido do current_state_name.
	for fighter in [_mm.fighter_p1, _mm.fighter_p2]:
		StateSnapshotScript._rebuild_fsm_refs(fighter)
		StateSnapshotScript._kill_vfx_tweens(fighter)
		fighter.sync_node_from_sim()
	SimClock.restore_state(snap["clock"])
	Engine.time_scale = float(snap["time_scale"])
	StrikeResolver._queue = (snap["strike_queue"] as Array).duplicate(true)
	StrikeResolver._scheduled = not StrikeResolver._queue.is_empty()
	var sim := _sim_physics()
	if sim:
		sim.overlaps = (snap["overlaps"] as Dictionary).duplicate()
		# Fronteira de frame: o proximo _begin_tick (manual, no
		# RollbackSession) recaptura detect_states do estado
		# restaurado, igual ao tick original.
		sim._skip_next_begin = false
		sim._in_tick = false
	last_restore_usec = Time.get_ticks_usec() - t0
	restore_count += 1
	restore_total_usec += last_restore_usec
	return true

func _restore_values(obj: Object, names: Array, values: Array) -> void:
	for i in names.size():
		var stored = values[i]
		if stored is Array:
			obj.set(names[i], stored.duplicate(true))
		elif stored is Dictionary and stored.has("__rng"):
			var atual = obj.get(names[i])
			if atual is RandomNumberGenerator:
				atual.seed = int(stored["__rng"][0])
				atual.state = int(stored["__rng"][1])
			else:
				var rng := RandomNumberGenerator.new()
				rng.seed = int(stored["__rng"][0])
				rng.state = int(stored["__rng"][1])
				obj.set(names[i], rng)
		elif stored is Dictionary:
			obj.set(names[i], stored.duplicate(true))
		else:
			obj.set(names[i], stored)

func _restore_geo(node: Node, geo: Array, is_sprite: bool) -> void:
	var n2 := node as Node2D
	n2.position = geo[0]
	n2.scale = geo[1]
	n2.rotation = geo[2]
	n2.visible = geo[3]
	n2.modulate = geo[4]
	n2.self_modulate = geo[5]
	n2.z_index = geo[6]
	if is_sprite and geo.size() > 7:
		var sprite := n2 as AnimatedSprite2D
		sprite.speed_scale = geo[13]
		sprite.flip_h = geo[11]
		sprite.flip_v = geo[12]
		sprite.offset = geo[14]
		sprite.centered = geo[15]
		var anim := String(geo[7])
		if anim != "" and sprite.sprite_frames \
				and sprite.sprite_frames.has_animation(anim) \
				and String(sprite.animation) != anim:
			sprite.animation = anim
		sprite.frame = int(geo[8])
		sprite.frame_progress = float(geo[9])
		if bool(geo[10]):
			if not sprite.is_playing():
				sprite.play()
				sprite.frame = int(geo[8])
				sprite.frame_progress = float(geo[9])
		else:
			sprite.pause()
	n2.reset_physics_interpolation()

func _restore_conns(sprite: AnimatedSprite2D, conns: Array) -> void:
	for signal_name in ["frame_changed", "animation_finished"]:
		for conn in sprite.get_signal_connection_list(signal_name):
			var callable: Callable = conn["callable"]
			var target = callable.get_object()
			if target is Node and _is_in_fight(target):
				sprite.disconnect(signal_name, callable)
	for conn in conns:
		var target: Node = conn[1]
		if is_instance_valid(target) and target.has_method(String(conn[2])):
			var callable := Callable(target, String(conn[2]))
			if not sprite.is_connected(String(conn[0]), callable):
				sprite.connect(String(conn[0]), callable)

func _sim_physics() -> Node:
	var cena := _mm.get_parent() if _mm else null
	return cena.get_node_or_null("SimPhysics") if cena else null

func avg_capture_ms() -> float:
	return capture_total_usec / 1000.0 / maxf(1.0, float(capture_count))

func avg_restore_ms() -> float:
	return restore_total_usec / 1000.0 / maxf(1.0, float(restore_count))
