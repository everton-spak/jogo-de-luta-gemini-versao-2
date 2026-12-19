extends SceneTree
# Validador de pacote de lutador (Super Bash Folds): manifesto com
# proveniencia/licenca por asset, asset faltando/sem declaracao,
# sprite compartilhado e referencia temporaria bloqueando publicacao.
# Rode: godot --headless --path . --script res://tests/test_fighter_package_validator.gd
const Validator := preload("res://tools/validate_fighters.gd")

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _manifest(cid: String, assets: Array) -> Dictionary:
	return {"character_id": cid, "display_name": cid, "assets": assets}

func _asset(path: String, provenance := "arte propria do autor",
		license_name := "propria", temporary := false,
		shared_ok := false) -> Dictionary:
	return {"path": path, "kind": "sprite", "provenance": provenance,
		"license": license_name, "temporary_reference": temporary,
		"shared_ok": shared_ok}

func _has(items: Array, fragment: String) -> bool:
	for item in items:
		if String(item).contains(fragment):
			return true
	return false

func _init() -> void:
	# Pacote valido: assets distintos, licenca preenchida.
	var ok := Validator.validate_data(
		[_manifest("a", [_asset("res://a/idle.png")]),
			_manifest("b", [_asset("res://b/idle.png")])],
		{"a": ["res://a/idle.png"], "b": ["res://b/idle.png"]},
		{"res://a/idle.png": true, "res://b/idle.png": true},
		["a", "b"])
	check(ok["errors"].is_empty() and ok["warnings"].is_empty()
		and ok["blockers"].is_empty(), "pacote valido passa limpo")

	# Asset declarado faltando.
	var missing := Validator.validate_data(
		[_manifest("a", [_asset("res://a/sumiu.png")])],
		{"a": []}, {}, ["a"])
	check(_has(missing["errors"], "nao existe"),
		"asset declarado faltando e erro")

	# Asset usado sem declaracao.
	var undeclared := Validator.validate_data(
		[_manifest("a", [_asset("res://a/idle.png")])],
		{"a": ["res://a/idle.png", "res://a/extra.png"]},
		{"res://a/idle.png": true}, ["a"])
	check(_has(undeclared["errors"], "sem declaracao"),
		"asset usado sem declaracao e erro")

	# Proveniencia/licenca vazias.
	var blank := Validator.validate_data(
		[_manifest("a", [_asset("res://a/idle.png", "", "")])],
		{"a": ["res://a/idle.png"]}, {"res://a/idle.png": true}, ["a"])
	check(_has(blank["errors"], "sem proveniencia")
		and _has(blank["errors"], "sem licenca"),
		"proveniencia e licenca vazias sao apontadas")

	# Sprite compartilhado sem shared_ok.
	var shared := Validator.validate_data(
		[_manifest("a", [_asset("res://sprites/")]),
			_manifest("b", [_asset("res://sprites/")])],
		{"a": ["res://sprites/idle.png"], "b": ["res://sprites/idle.png"]},
		{"res://sprites/": true}, ["a", "b"])
	check(_has(shared["warnings"], "compartilhado"),
		"sprite compartilhado entre lutadores e apontado")

	# Compartilhado intencional com shared_ok dos dois lados nao avisa.
	var shared_ok := Validator.validate_data(
		[_manifest("a", [_asset("res://fx/", "proprio", "propria", false, true)]),
			_manifest("b", [_asset("res://fx/", "proprio", "propria", false, true)])],
		{"a": ["res://fx/hit.png"], "b": ["res://fx/hit.png"]},
		{"res://fx/": true}, ["a", "b"])
	check(shared_ok["warnings"].is_empty(),
		"compartilhado com shared_ok nao gera aviso")

	# Referencia temporaria / licenca desconhecida bloqueia publicacao.
	var temporary := Validator.validate_data(
		[_manifest("a", [_asset("res://ref/", "referencia", "desconhecida", true)])],
		{"a": ["res://ref/idle.png"]}, {"res://ref/": true}, ["a"])
	check(_has(temporary["blockers"], "referencia temporaria")
		and _has(temporary["blockers"], "licenca desconhecida"),
		"referencia temporaria bloqueia publicacao/venda")

	# Lutador do roster sem manifesto.
	var no_manifest := Validator.validate_data([], {}, {}, ["novo"])
	check(_has(no_manifest["errors"], "sem manifesto"),
		"lutador sem manifesto e erro")

	# Projeto real: sem erros, mas compartilhado + bloqueios honestos.
	var real := Validator.validate_project()
	check(real["errors"].is_empty(),
		"projeto real sem erros de pacote (%s)" % str(real["errors"]))
	check(_has(real["warnings"], "compartilhado"),
		"projeto real aponta sprite compartilhado balanced/zoner")
	check(_has(real["blockers"], "balanced")
		and _has(real["blockers"], "zoner"),
		"projeto real aponta referencia bloqueando publicacao dos dois")
	check(Validator.format_report(real).contains("NAO publicavel"),
		"relatorio real diz que nao e publicavel ainda")

	print("TESTE VALIDADOR DE PACOTE: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
