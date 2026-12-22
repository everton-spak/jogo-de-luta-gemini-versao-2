extends RefCounted

# Prompts dinamicos por dispositivo (ideia do DARKLINGS, aprovada em
# 2026-12-21): as telas mostram a tecla/botao que esta ligado de
# verdade a cada acao do P1 (rebinding F12), com o rotulo do ultimo
# dispositivo usado (teclado ou controle). So exibicao: nenhum
# gameplay, comando ou numero muda.
#
# Cada acao tem UM binding (tecla OU botao, ver KeyBindings). Se o
# ultimo dispositivo nao e o do binding, o prompt mostra o binding
# real com o prefixo do dispositivo dele ("Teclado: Q" usando o
# controle, "Controle: Botao A" usando o teclado) -- nunca um texto
# vazio ou uma tecla que nao dispara a acao.
const KeyBindingsScript := preload("res://components/input/KeyBindings.gd")

const DEVICE_KEY := "key"
const DEVICE_JOY := "joy"

static var _last_device: String = DEVICE_KEY


static func last_device() -> String:
	return _last_device


static func set_last_device(device: String) -> bool:
	if device != DEVICE_KEY and device != DEVICE_JOY:
		return false
	if device == _last_device:
		return false
	_last_device = device
	return true


static func reset_last_device() -> void:
	_last_device = DEVICE_KEY


# Registra o dispositivo de um evento de entrada. Devolve true se o
# ultimo dispositivo mudou (a tela precisa redesenhar os prompts).
# Soltar tecla/botao e eco de teclado nao contam; eixo do controle
# conta so fora da zona morta.
static func note_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			return set_last_device(DEVICE_KEY)
	elif event is InputEventJoypadButton:
		if (event as InputEventJoypadButton).pressed:
			return set_last_device(DEVICE_JOY)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.5:
			return set_last_device(DEVICE_JOY)
	return false


static func device_label(device: String = "") -> String:
	var d := device if device != "" else _last_device
	return "controle" if d == DEVICE_JOY else "teclado"


# Prompt de uma acao do P1 no dispositivo dado (padrao: o ultimo
# usado). Binding de outro dispositivo aparece com prefixo, pra
# deixar claro onde apertar.
static func prompt_for(action: String, device: String = "") -> String:
	var d := device if device != "" else _last_device
	var binding: Dictionary = KeyBindingsScript.current_binding(action)
	if binding.is_empty():
		return "(sem tecla/botao)"
	var nome := KeyBindingsScript.binding_name(binding)
	if String(binding.get("type", "")) == DEVICE_JOY:
		nome = nome.trim_prefix("Gamepad ")
	if String(binding.get("type", "")) != d:
		var prefixo := "Controle" if String(binding.get("type", "")) == DEVICE_JOY else "Teclado"
		return "%s: %s" % [prefixo, nome]
	return nome


# Linha curta com os 8 prompts do P1 (rodape/ajuda de treino).
static func p1_prompt_line(device: String = "") -> String:
	var d := device if device != "" else _last_device
	return "P1 (%s): %s/%s mover | %s pular | %s agachar | %s LP | %s HP | %s LK | %s HK" % [
		device_label(d),
		prompt_for("p1_left", d), prompt_for("p1_right", d),
		prompt_for("p1_up", d), prompt_for("p1_down", d),
		prompt_for("p1_punch_light", d), prompt_for("p1_punch_heavy", d),
		prompt_for("p1_kick_light", d), prompt_for("p1_kick_heavy", d),
	]


# Linha de botoes pros Combo Trials (os passos usam notacao LP/HP).
static func buttons_prompt_line(device: String = "") -> String:
	var d := device if device != "" else _last_device
	return "Botoes (%s): LP=%s HP=%s LK=%s HK=%s" % [
		device_label(d),
		prompt_for("p1_punch_light", d), prompt_for("p1_punch_heavy", d),
		prompt_for("p1_kick_light", d), prompt_for("p1_kick_heavy", d),
	]


static func _bbcode_escape(texto: String) -> String:
	return texto.replace("[", "[lb]")


# Linha do P1 pro painel de comandos (F2, RichTextLabel com BBCode).
static func p1_controls_bbcode(device: String = "") -> String:
	var d := device if device != "" else _last_device
	return "[b][color=#66ccff]CONTROLES P1 (%s):[/color][/b]  %s/%s mover  |  %s pular  |  %s agachar  |  [b]%s[/b]: Soco Fraco (LP)  |  [b]%s[/b]: Soco Forte (HP)  |  [b]%s[/b]: Chute Fraco (LK)  |  [b]%s[/b]: Chute Forte (HK)" % [
		device_label(d),
		_bbcode_escape(prompt_for("p1_left", d)),
		_bbcode_escape(prompt_for("p1_right", d)),
		_bbcode_escape(prompt_for("p1_up", d)),
		_bbcode_escape(prompt_for("p1_down", d)),
		_bbcode_escape(prompt_for("p1_punch_light", d)),
		_bbcode_escape(prompt_for("p1_punch_heavy", d)),
		_bbcode_escape(prompt_for("p1_kick_light", d)),
		_bbcode_escape(prompt_for("p1_kick_heavy", d)),
	]
