extends SceneTree

# Validador de pacote de lutador com proveniencia por asset
# (ideia do Super Bash Folds, aprovada em 2026-12-19).
#
# Cada lutador tem um manifesto JSON em data/characters/manifests/
# declarando os assets que usa, com proveniencia e licenca por asset
# (arquivo ou pasta). O validador confere:
#   ERRO  - manifesto faltando/invalido, asset declarado inexistente,
#           asset usado sem declaracao, proveniencia/licenca vazias,
#           declaracao duplicada.
#   AVISO - sprite/asset compartilhado entre lutadores sem shared_ok,
#           asset declarado nao usado, e BLOQUEIO DE PUBLICACAO para
#           referencia temporaria ou licenca desconhecida.
#
# Rode headless:
#   godot --headless --path . --script res://tools/validate_fighters.gd
#   godot --headless --path . --script res://tools/validate_fighters.gd -- --strict-publication
#
# Saida: 0 = sem erros (avisos permitidos); 1 = erros;
# com --strict-publication, 2 = ha bloqueio de publicacao/venda.
# Nao toca gameplay nem balanceamento: e ferramenta de pacote.

const MANIFEST_DIR := "res://data/characters/manifests"
const CHARACTERS_DIR := "res://data/characters"
const ASSET_EXTENSIONS := ["png", "jpg", "jpeg", "webp", "svg",
	"wav", "ogg", "mp3", "ttf", "otf"]
const UNKNOWN_LICENSES := ["desconhecida", "desconhecido", "unknown", "?"]

# ---------- logica pura (testavel sem filesystem) ----------

static func _norm(path: String) -> String:
	return path.strip_edges()

static func _covers(declared: String, used: String) -> bool:
	if declared == used:
		return true
	# Declaracao de pasta cobre tudo abaixo dela.
	return declared.ends_with("/") and used.begins_with(declared)

static func _covering_entry(manifest: Dictionary, used: String) -> Dictionary:
	for entry in manifest.get("assets", []):
		if typeof(entry) == TYPE_DICTIONARY \
				and _covers(_norm(String(entry.get("path", ""))), used):
			return entry
	return {}

# manifests: Array de Dictionary (manifesto ja parseado).
# used_by_character: character_id -> Array de caminhos usados.
# existing_paths: Dictionary caminho -> true (arquivos e pastas).
# roster_ids: Array de character_id esperados (vazio = nao conferir).
static func validate_data(manifests: Array, used_by_character: Dictionary,
		existing_paths: Dictionary, roster_ids: Array = []) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var blockers: Array = []
	var by_id: Dictionary = {}
	for manifest in manifests:
		if typeof(manifest) != TYPE_DICTIONARY:
			errors.append("manifesto invalido (nao e um objeto JSON)")
			continue
		var cid := String(manifest.get("character_id", "")).strip_edges()
		if cid.is_empty():
			errors.append("manifesto sem character_id")
			continue
		if by_id.has(cid):
			errors.append("%s: manifesto duplicado" % cid)
		by_id[cid] = manifest
	for rid in roster_ids:
		if not by_id.has(String(rid)):
			errors.append("%s: lutador do roster sem manifesto" % String(rid))

	for cid in by_id.keys():
		var manifest: Dictionary = by_id[cid]
		var assets: Array = manifest.get("assets", [])
		if assets.is_empty():
			errors.append("%s: manifesto sem nenhum asset declarado" % cid)
		var declared_seen: Dictionary = {}
		for entry in assets:
			if typeof(entry) != TYPE_DICTIONARY:
				errors.append("%s: entrada de asset invalida" % cid)
				continue
			var path := _norm(String(entry.get("path", "")))
			if path.is_empty():
				errors.append("%s: asset sem path" % cid)
				continue
			if declared_seen.has(path):
				errors.append("%s: asset declarado duas vezes: %s" % [cid, path])
			declared_seen[path] = true
			if not existing_paths.has(path):
				errors.append("%s: asset declarado nao existe: %s" % [cid, path])
			var provenance := String(entry.get("provenance", "")).strip_edges()
			var license_name := String(entry.get("license", "")).strip_edges()
			if provenance.is_empty():
				errors.append("%s: asset sem proveniencia: %s" % [cid, path])
			if license_name.is_empty():
				errors.append("%s: asset sem licenca: %s" % [cid, path])
			elif UNKNOWN_LICENSES.has(license_name.to_lower()):
				blockers.append("%s: licenca desconhecida bloqueia " % cid
					+ "publicacao/venda: %s" % path)
			if bool(entry.get("temporary_reference", false)):
				blockers.append("%s: referencia temporaria bloqueia " % cid
					+ "publicacao/venda: %s" % path)
		# Asset usado precisa estar declarado.
		for used in used_by_character.get(cid, []):
			var used_path := _norm(String(used))
			if _covering_entry(manifest, used_path).is_empty():
				errors.append("%s: asset usado sem declaracao: %s"
					% [cid, used_path])
		# Asset declarado (arquivo) nao usado: aviso, nao erro.
		for entry in assets:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var path := _norm(String(entry.get("path", "")))
			if path.is_empty() or path.ends_with("/"):
				continue
			var used_list: Array = used_by_character.get(cid, [])
			if not used_list.has(path):
				warnings.append("%s: asset declarado nao usado: %s" % [cid, path])

	# Asset usado por mais de um lutador sem shared_ok dos dois lados.
	var users_by_asset: Dictionary = {}
	for cid in by_id.keys():
		for used in used_by_character.get(cid, []):
			var used_path := _norm(String(used))
			if not users_by_asset.has(used_path):
				users_by_asset[used_path] = []
			if not users_by_asset[used_path].has(cid):
				users_by_asset[used_path].append(cid)
	var shared_by_pair: Dictionary = {}
	for used_path in users_by_asset.keys():
		var users: Array = users_by_asset[used_path]
		if users.size() < 2:
			continue
		var all_shared_ok := true
		for cid in users:
			var entry := _covering_entry(by_id[cid], used_path)
			if not bool(entry.get("shared_ok", false)):
				all_shared_ok = false
		if all_shared_ok:
			continue
		users.sort()
		var pair := " + ".join(users)
		if not shared_by_pair.has(pair):
			shared_by_pair[pair] = []
		shared_by_pair[pair].append(used_path)
	for pair in shared_by_pair.keys():
		var shared: Array = shared_by_pair[pair]
		shared.sort()
		warnings.append("asset compartilhado entre %s: %d arquivo(s), ex.: %s"
			% [pair, shared.size(), String(shared[0])])
	return {"errors": errors, "warnings": warnings, "blockers": blockers,
		"characters": by_id.keys()}

static func format_report(result: Dictionary) -> String:
	var lines: Array = []
	lines.append("VALIDADOR DE PACOTE DE LUTADOR")
	lines.append("lutadores: %s" % ", ".join(result.get("characters", [])))
	var errors: Array = result.get("errors", [])
	var warnings: Array = result.get("warnings", [])
	var blockers: Array = result.get("blockers", [])
	lines.append("ERROS (%d):" % errors.size())
	for e in errors:
		lines.append("  [ERRO] " + String(e))
	lines.append("AVISOS (%d):" % warnings.size())
	for w in warnings:
		lines.append("  [AVISO] " + String(w))
	lines.append("BLOQUEIOS DE PUBLICACAO/VENDA (%d):" % blockers.size())
	for b in blockers:
		lines.append("  [BLOQUEIO] " + String(b))
	if errors.is_empty() and blockers.is_empty():
		lines.append("RESULTADO: pacote valido e publicavel.")
	elif errors.is_empty():
		lines.append("RESULTADO: pacote valido para desenvolvimento, "
			+ "mas NAO publicavel/vendavel ate resolver os bloqueios.")
	else:
		lines.append("RESULTADO: pacote INVALIDO, corrija os erros.")
	return "\n".join(lines)

# ---------- coleta no projeto real ----------

static func _path_exists(path: String) -> bool:
	if path.ends_with("/"):
		return DirAccess.open(path) != null
	return FileAccess.file_exists(path)

static func _roster_ids() -> Array:
	var ids: Array = []
	var dir := DirAccess.open(CHARACTERS_DIR)
	if dir == null:
		return ids
	for file_name in dir.get_files():
		if file_name.ends_with(".tres"):
			var data = load(CHARACTERS_DIR + "/" + file_name)
			if data != null and data.get("character_id") != null:
				ids.append(String(data.character_id))
	ids.sort()
	return ids

static func _load_manifests() -> Dictionary:
	var manifests: Array = []
	var errors: Array = []
	var dir := DirAccess.open(MANIFEST_DIR)
	if dir == null:
		return {"manifests": manifests,
			"errors": ["pasta de manifestos nao encontrada: " + MANIFEST_DIR]}
	var files := dir.get_files()
	files.sort()
	for file_name in files:
		if not file_name.ends_with(".json"):
			continue
		var path := MANIFEST_DIR + "/" + file_name
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("manifesto ilegivel (JSON invalido): " + path)
		else:
			manifests.append(parsed)
	return {"manifests": manifests, "errors": errors}

# Assets usados = ext_resource de midia (imagem/audio/fonte) nas fontes declaradas
# em usage_sources do manifesto.
static func _used_assets(manifest: Dictionary) -> Array:
	var used: Array = []
	for source in manifest.get("usage_sources", []):
		var source_path := _norm(String(source))
		var text := FileAccess.get_file_as_string(source_path)
		for line in text.split("\n"):
			if not line.begins_with("[ext_resource"):
				continue
			var marker := "path=\""
			var start := line.find(marker)
			if start < 0:
				continue
			start += marker.length()
			var end := line.find("\"", start)
			if end < 0:
				continue
			var asset_path := line.substr(start, end - start)
			var ext := asset_path.get_extension().to_lower()
			if ASSET_EXTENSIONS.has(ext) and not used.has(asset_path):
				used.append(asset_path)
	used.sort()
	return used

static func validate_project() -> Dictionary:
	var loaded := _load_manifests()
	var manifests: Array = loaded["manifests"]
	var used_by_character: Dictionary = {}
	var existing_paths: Dictionary = {}
	for manifest in manifests:
		var cid := String(manifest.get("character_id", ""))
		used_by_character[cid] = _used_assets(manifest)
		for entry in manifest.get("assets", []):
			if typeof(entry) == TYPE_DICTIONARY:
				var path := _norm(String(entry.get("path", "")))
				if _path_exists(path):
					existing_paths[path] = true
	var result := validate_data(manifests, used_by_character,
		existing_paths, _roster_ids())
	for e in loaded["errors"]:
		result["errors"].append(e)
	return result

func _init() -> void:
	# Rodando como teste (preload), _init nao deve executar a CLI:
	# so roda quando este script e o script principal.
	if OS.get_cmdline_user_args().has("--from-test"):
		return
	var strict := OS.get_cmdline_user_args().has("--strict-publication")
	var result := validate_project()
	print(format_report(result))
	if not result["errors"].is_empty():
		quit(1)
	elif strict and not result["blockers"].is_empty():
		quit(2)
	else:
		quit(0)
