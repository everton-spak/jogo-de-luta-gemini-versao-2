extends RefCounted

# Rebinding de controles do P1 (ideia do Castagne, aprovada em 2026-12-14).
# O jogo ja le tudo pelo InputMap (acoes p1_* no project.godot), entao
# remapear e so trocar os eventos da acao no InputMap em tempo de execucao:
# nenhum gameplay, comando composto ou numero muda.
#
# Cada acao tem UM binding: tecla do teclado ou botao de gamepad.
# Binding = {"type": "key"|"joy", "code": int}
# Persistencia: ConfigFile em user://key_bindings.cfg, secao "p1",
# valor "key:<physical_keycode>" ou "joy:<button_index>".
# Gamepad usa device -1 (qualquer controle conectado).

const ACTIONS := [
	"p1_left", "p1_right", "p1_up", "p1_down",
	"p1_punch_light", "p1_punch_heavy", "p1_kick_light", "p1_kick_heavy",
]

const LABELS := {
	"p1_left": "Esquerda",
	"p1_right": "Direita",
	"p1_up": "Cima (pulo)",
	"p1_down": "Baixo (agachar)",
	"p1_punch_light": "LP - soco fraco",
	"p1_punch_heavy": "HP - soco forte",
	"p1_kick_light": "LK - chute fraco",
	"p1_kick_heavy": "HK - chute forte",
}

const DEFAULT_PATH := "user://key_bindings.cfg"

# Padrao capturado do InputMap na primeira chamada, antes de qualquer
# remapeamento da sessao (ou seja, os valores do project.godot).
static var _defaults: Dictionary = {}


static func ensure_defaults() -> void:
	if not _defaults.is_empty():
		return
	for action in ACTIONS:
		_defaults[action] = current_binding(action)


static func defaults() -> Dictionary:
	ensure_defaults()
	return _defaults.duplicate(true)


# Binding atual da acao lido do InputMap (primeiro evento).
static func current_binding(action: String) -> Dictionary:
	if not InputMap.has_action(action):
		return {}
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code := (event as InputEventKey).physical_keycode
			if code == 0:
				code = (event as InputEventKey).keycode
			return {"type": "key", "code": int(code)}
		if event is InputEventJoypadButton:
			return {"type": "joy", "code": int((event as InputEventJoypadButton).button_index)}
	return {}


static func all_bindings() -> Dictionary:
	var out := {}
	for action in ACTIONS:
		out[action] = current_binding(action)
	return out


static func apply_binding(action: String, binding: Dictionary) -> bool:
	if not InputMap.has_action(action) or binding.is_empty():
		return false
	InputMap.action_erase_events(action)
	if String(binding.get("type", "")) == "joy":
		var ev := InputEventJoypadButton.new()
		ev.device = -1
		ev.button_index = int(binding.get("code", 0)) as JoyButton
		InputMap.action_add_event(action, ev)
	else:
		var ev := InputEventKey.new()
		ev.device = -1
		ev.physical_keycode = int(binding.get("code", 0)) as Key
		InputMap.action_add_event(action, ev)
	return true


static func bindings_equal(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() \
		and String(a.get("type", "")) == String(b.get("type", "")) \
		and int(a.get("code", -1)) == int(b.get("code", -2))


# Outra acao que ja usa esse binding, ou "" se estiver livre.
static func find_conflict(action: String, binding: Dictionary) -> String:
	for other in ACTIONS:
		if other == action:
			continue
		if bindings_equal(current_binding(other), binding):
			return other
	return ""


# Teclas reservadas do sistema/menus: nao podem virar binding.
static func is_reserved_key(code: int) -> bool:
	if code in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		return true
	return code >= KEY_F1 and code <= KEY_F12


# Remapeia a acao. Se o binding ja for de outra acao, TROCA os dois
# (ninguem fica sem tecla) e devolve {"ok": true, "swapped_with": outra}.
# Tecla reservada: {"ok": false, "reason": "reserved"} sem mudar nada.
static func rebind(action: String, binding: Dictionary) -> Dictionary:
	ensure_defaults()
	if String(binding.get("type", "")) == "key" \
			and is_reserved_key(int(binding.get("code", 0))):
		return {"ok": false, "reason": "reserved", "swapped_with": ""}
	var previous := current_binding(action)
	var conflict := find_conflict(action, binding)
	if conflict != "" and not previous.is_empty():
		apply_binding(conflict, previous)
	apply_binding(action, binding)
	return {"ok": true, "reason": "", "swapped_with": conflict}


static func restore_defaults() -> void:
	ensure_defaults()
	for action in ACTIONS:
		apply_binding(action, _defaults[action])


static func save_bindings(path: String = DEFAULT_PATH) -> bool:
	var cfg := ConfigFile.new()
	for action in ACTIONS:
		var b := current_binding(action)
		if not b.is_empty():
			cfg.set_value("p1", action, "%s:%d" % [String(b["type"]), int(b["code"])])
	return cfg.save(path) == OK


# Carrega e aplica. Arquivo ausente/invalido: mantem o InputMap como esta
# (padrao do project.godot) e devolve false.
static func load_bindings(path: String = DEFAULT_PATH) -> bool:
	ensure_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	var applied := false
	for action in ACTIONS:
		var raw := String(cfg.get_value("p1", action, ""))
		var parts := raw.split(":")
		if parts.size() != 2 or not parts[1].is_valid_int():
			continue
		if parts[0] == "key" and is_reserved_key(int(parts[1])):
			continue
		if apply_binding(action, {"type": parts[0], "code": int(parts[1])}):
			applied = true
	return applied


# Nome legivel do botao de controle (rotulo generico tipo Xbox; o
# numero fica junto pra nao confundir controles com outro layout).
static func joy_button_name(code: int) -> String:
	match code:
		JOY_BUTTON_A: return "Botao A"
		JOY_BUTTON_B: return "Botao B"
		JOY_BUTTON_X: return "Botao X"
		JOY_BUTTON_Y: return "Botao Y"
		JOY_BUTTON_BACK: return "Botao Back"
		JOY_BUTTON_GUIDE: return "Botao Guide"
		JOY_BUTTON_START: return "Botao Start"
		JOY_BUTTON_LEFT_STICK: return "Botao L3"
		JOY_BUTTON_RIGHT_STICK: return "Botao R3"
		JOY_BUTTON_LEFT_SHOULDER: return "Botao LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "Botao RB"
		JOY_BUTTON_DPAD_UP: return "Direcional cima"
		JOY_BUTTON_DPAD_DOWN: return "Direcional baixo"
		JOY_BUTTON_DPAD_LEFT: return "Direcional esquerda"
		JOY_BUTTON_DPAD_RIGHT: return "Direcional direita"
		_: return "Botao %d" % code


static func binding_name(binding: Dictionary) -> String:
	if binding.is_empty():
		return "(sem tecla)"
	if String(binding.get("type", "")) == "joy":
		var code := int(binding.get("code", 0))
		return "Gamepad %s (%d)" % [joy_button_name(code), code]
	var code := int(binding.get("code", 0))
	match code:
		KEY_LEFT: return "Seta esquerda"
		KEY_RIGHT: return "Seta direita"
		KEY_UP: return "Seta cima"
		KEY_DOWN: return "Seta baixo"
		KEY_SPACE: return "Espaco"
		KEY_ENTER, KEY_KP_ENTER: return "Enter"
		KEY_ESCAPE: return "Esc"
	var nome := OS.get_keycode_string(code as Key)
	return nome if nome != "" else "Tecla %d" % code
