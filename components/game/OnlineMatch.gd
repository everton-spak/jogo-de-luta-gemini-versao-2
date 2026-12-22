class_name OnlineMatch
extends Node

# Transporte e interface do online 1v1 (determinismo etapa 5,
# ideia do DARKLINGS aprovada pelo Everton em 2026-12-21): UDP
# direto (PacketPeerUDP) entre os dois jogadores, sem conta e
# sem servidor externo. O nucleo de rollback (predicao,
# re-simulacao, hash/desync) fica no RollbackSession; aqui so
# tem socket, handshake e o relogio de parede que chama
# session.advance() uma vez por tick de fisica.
#
# Como usar (tela de selecao):
# - H: hospedar na porta configurada (padrao 7777) e esperar o
#   oponente. O personagem escolhido com A/D vira o P1.
# - J: entrar no IP:porta configurado. O personagem escolhido
#   com A/D vira o P2 (na maquina do guest ele joga com os
#   controles do P1, incluindo rebinding F12).
# - Esc: cancela a espera ou sai da partida.
# Configuracao em user://online.cfg, secao [online]: ip, porta,
# input_delay (frames, padrao 2). Argumentos de linha de comando
# sobrescrevem: --online-host[=porta], --online-join=ip[:porta],
# --online-delay=N (e ja entram hospedando/conectando ao abrir).
#
# Handshake: guest manda HELLO (personagem, delay desejado) ate
# o host responder START (personagens dos dois, delay do host,
# que e o autoritativo). O host comeca no envio do START e o
# guest na recepcao; o input delay + stall da janela absorvem a
# diferenca de relogio, e pacotes de input que chegam antes do
# START ficam guardados por numero de frame na sessao.
#
# Limites honestos: sem NAT traversal — atras de roteador, o
# host precisa liberar/redirecionar a porta UDP (port
# forwarding) ou os dois estarem na mesma rede; sem lobby,
# matchmaking, espectadores, criptografia ou autenticacao
# (pacote de outro IP:porta que nao o do par e ignorado, mas
# nada impede falsificacao; desync detecta divergencia de
# simulacao, nao trapaca). Perda de pacote e coberta pela
# redundancia de inputs do RollbackSession; jitter alem da
# janela vira stall (jogo espera), nao divergencia.

const RollbackSessionScript := preload("res://components/game/RollbackSession.gd")

const PACKET_MAGIC := "RLB1"
const PACKET_HELLO := 1
const PACKET_START := 2
const PACKET_BYE := 4
const PROTOCOL_VERSION := 1
const DEFAULT_PORT := 7777
const DEFAULT_IP := "127.0.0.1"
const DEFAULT_DELAY := 2
const ROLLBACK_WINDOW := 16
const HELLO_RESEND_TICKS := 30
const JOIN_TIMEOUT_TICKS := 60 * 20

enum OnlineState { IDLE, HOST_WAITING, JOINING, PLAYING, ERROR }

var _mm: MatchManager = null
var _udp: PacketPeerUDP = null
var _session = null # RollbackSession
var state: OnlineState = OnlineState.IDLE
var _peer_ip: String = ""
var _peer_port: int = 0
var _tick: int = 0
var _state_tick: int = 0
var _config_ip: String = DEFAULT_IP
var _config_port: int = DEFAULT_PORT
var _config_delay: int = DEFAULT_DELAY
var _auto_action: String = ""
# Teste injeta input local sem teclado: Callable -> int (mask).
var local_mask_provider: Callable = Callable()
var last_error: String = ""
var _early_input_packets: Array = []

func setup(mm: MatchManager) -> void:
	_mm = mm
	process_physics_priority = -100
	_load_config()
	_parse_cmdline()

func _ready() -> void:
	if _auto_action == "host":
		host(_config_port)
	elif _auto_action == "join":
		join(_config_ip, _config_port)

func is_busy() -> bool:
	return state != OnlineState.IDLE

func session():
	return _session

# ============================================================
# Configuracao
# ============================================================

func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://online.cfg") == OK:
		_config_ip = String(cfg.get_value("online", "ip", DEFAULT_IP))
		_config_port = int(cfg.get_value("online", "porta", DEFAULT_PORT))
		_config_delay = clampi(
			int(cfg.get_value("online", "input_delay", DEFAULT_DELAY)), 0, 8)

func _parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg == "--online-host":
			_auto_action = "host"
		elif arg.begins_with("--online-host="):
			_auto_action = "host"
			_config_port = int(arg.trim_prefix("--online-host="))
		elif arg.begins_with("--online-join="):
			_auto_action = "join"
			var alvo := arg.trim_prefix("--online-join=")
			var partes := alvo.rsplit(":", true, 1)
			_config_ip = partes[0]
			if partes.size() > 1:
				_config_port = int(partes[1])
		elif arg.begins_with("--online-delay="):
			_config_delay = clampi(
				int(arg.trim_prefix("--online-delay=")), 0, 8)

# ============================================================
# Host / join / sair
# ============================================================

func host_from_config() -> void:
	host(_config_port)

func join_from_config() -> void:
	join(_config_ip, _config_port)

func host(port: int) -> bool:
	if state != OnlineState.IDLE:
		return false
	_udp = PacketPeerUDP.new()
	# Bind IPv4 explicito: com o curinga padrao ("*") o socket
	# nasce IPv6 nesta maquina e a resposta pro guest IPv4 nao
	# chega (medido em loopback). Online v1 e IPv4.
	var err := _udp.bind(port, "0.0.0.0")
	if err != OK:
		_fail("nao consegui abrir a porta UDP %d (erro %d); ela pode estar em uso" % [port, err])
		return false
	_config_port = port
	_peer_ip = ""
	_peer_port = 0
	state = OnlineState.HOST_WAITING
	_state_tick = _tick
	_banner("ONLINE: HOSPEDANDO",
		"porta UDP %d | esperando oponente entrar (J) | Esc cancela" % port)
	return true

func join(ip: String, port: int) -> bool:
	if state != OnlineState.IDLE:
		return false
	_udp = PacketPeerUDP.new()
	_peer_ip = ip
	_peer_port = port
	# connect_to_host (nao set_dest_address): sem ele put_packet
	# retorna FAILED no PacketPeerUDP do Godot 4.6.
	var err := _udp.connect_to_host(ip, port)
	if err != OK:
		_fail("nao consegui conectar em %s:%d (erro %d)" % [ip, port, err])
		return false
	state = OnlineState.JOINING
	_state_tick = _tick
	_send_hello()
	_banner("ONLINE: CONECTANDO",
		"%s:%d | Esc cancela" % [ip, port])
	return true

func disconnect_match(reason: String = "") -> void:
	if state == OnlineState.PLAYING and _udp and _peer_ip != "":
		_send_simple(PACKET_BYE)
	_teardown()
	if reason != "":
		_banner("ONLINE: ENCERRADO", reason)
	if _mm:
		_mm.end_online_match()

func _teardown() -> void:
	if _session:
		_session.stop()
		_session = null
	if _udp:
		_udp.close()
		_udp = null
	state = OnlineState.IDLE
	_peer_ip = ""
	_peer_port = 0

func _fail(message: String) -> void:
	last_error = message
	_teardown()
	state = OnlineState.ERROR
	_banner("ONLINE: ERRO", message + " | Esc volta")
	push_warning("[OnlineMatch] " + message)

func _banner(title: String, sub: String) -> void:
	if _mm:
		_mm.banner_requested.emit(title, sub, Color(0.55, 0.85, 1.0), 999.0)
	print("[OnlineMatch] ", title, " — ", sub)

# ============================================================
# Tick: poll de pacotes + avanco da sessao
# ============================================================

func _physics_process(_delta: float) -> void:
	tick()

# Publico pro teste de loopback dirigir sem a engine.
func tick() -> void:
	_tick += 1
	if state == OnlineState.IDLE or state == OnlineState.ERROR:
		return
	_poll_packets()
	match state:
		OnlineState.JOINING:
			if (_tick - _state_tick) % HELLO_RESEND_TICKS == 0:
				_send_hello()
			if _tick - _state_tick > JOIN_TIMEOUT_TICKS:
				_fail("sem resposta de %s:%d (host aberto? porta UDP liberada?)"
					% [_peer_ip, _peer_port])
		OnlineState.PLAYING:
			if _session == null:
				return
			var mask: int
			if local_mask_provider.is_valid():
				mask = int(local_mask_provider.call())
			else:
				mask = RollbackSessionScript.sample_local_mask("p1_")
			_session.advance(mask)
			_send_input_packet()

func _poll_packets() -> void:
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var data := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		_handle_packet(data, ip, port)
		if state == OnlineState.IDLE or state == OnlineState.ERROR:
			return

func _handle_packet(data: PackedByteArray, ip: String, port: int) -> void:
	if data.size() < 5:
		return
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = data
	if buf.get_data(4)[1].get_string_from_utf8() != PACKET_MAGIC:
		return
	var tipo := buf.get_u8()
	# Depois do handshake so o par fala; antes, o host aceita o
	# primeiro HELLO e o guest so aceita do endereco discado.
	if state == OnlineState.PLAYING and (ip != _peer_ip or port != _peer_port):
		return
	match tipo:
		PACKET_HELLO:
			if state == OnlineState.HOST_WAITING:
				_on_hello(buf, ip, port)
		PACKET_START:
			if state == OnlineState.JOINING and ip == _peer_ip and port == _peer_port:
				_on_start(buf)
		RollbackSessionScript.PACKET_INPUT:
			if state == OnlineState.PLAYING and _session:
				_session.receive_packet(data)
			elif state == OnlineState.JOINING:
				# Input do host chegou antes do START (reordenacao
				# UDP): guarda pra sessao assim que ela nascer.
				_early_input_packets.append(data)
		PACKET_BYE:
			if state == OnlineState.PLAYING:
				var stats: Dictionary = _session.stats() if _session else {}
				disconnect_match("o oponente saiu | frames %d, rollbacks %d"
					% [int(stats.get("current_frame", 0)),
						int(stats.get("rollbacks", 0))])

func _on_hello(buf: StreamPeerBuffer, ip: String, port: int) -> void:
	if buf.get_available_bytes() < 3:
		return
	var version := buf.get_u8()
	var guest_char := buf.get_u8()
	buf.get_u8() # delay desejado do guest; o do host manda
	if version != PROTOCOL_VERSION:
		_banner("ONLINE: VERSAO DIFERENTE",
			"oponente com protocolo v%d, aqui v%d" % [version, PROTOCOL_VERSION])
		return
	_peer_ip = ip
	_peer_port = port
	# Conecta o socket ja bindado no par (mantem a porta local);
	# sem isso put_packet do host retorna FAILED.
	_udp.connect_to_host(ip, port)
	var host_char := _mm.p1_character_index if _mm else 0
	_send_start(host_char, guest_char)
	_begin_session(1, host_char, guest_char, _config_delay)

func _on_start(buf: StreamPeerBuffer) -> void:
	if buf.get_available_bytes() < 4:
		return
	var version := buf.get_u8()
	var host_char := buf.get_u8()
	var guest_char := buf.get_u8()
	var delay := buf.get_u8()
	if version != PROTOCOL_VERSION:
		_fail("host com protocolo v%d, aqui v%d" % [version, PROTOCOL_VERSION])
		return
	_begin_session(2, host_char, guest_char, delay)
	for data in _early_input_packets:
		if _session:
			_session.receive_packet(data)
	_early_input_packets.clear()

func _begin_session(side: int, host_char: int, guest_char: int,
		delay: int) -> void:
	_mm.start_online_match(host_char, guest_char)
	_session = RollbackSessionScript.new()
	_session.desync_detected.connect(_on_desync)
	_session.session_error.connect(_on_session_error)
	_session.start(_mm, side, delay, ROLLBACK_WINDOW)
	state = OnlineState.PLAYING
	_state_tick = _tick
	_banner("ONLINE: LUTANDO",
		"%s | input delay %d frames | Esc sai" % [
			"host (P1)" if side == 1 else "guest (P2)", delay])

func _on_desync(frame: int, local_hash: String, remote_hash: String) -> void:
	_banner("ONLINE: DESYNC",
		"frame %d divergiu (local %s, remoto %s); partida travada, Esc sai"
		% [frame, local_hash, remote_hash])
	push_error("[OnlineMatch] desync frame %d local %s remoto %s"
		% [frame, local_hash, remote_hash])

func _on_session_error(message: String) -> void:
	if state == OnlineState.PLAYING:
		_banner("ONLINE: ERRO DE SESSAO", message + " | Esc sai")
	push_error("[OnlineMatch] " + message)

# ============================================================
# Envio
# ============================================================

func _send_hello() -> void:
	if _udp == null:
		return
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_data(PACKET_MAGIC.to_utf8_buffer())
	buf.put_u8(PACKET_HELLO)
	buf.put_u8(PROTOCOL_VERSION)
	buf.put_u8(_mm.p1_character_index if _mm else 0)
	buf.put_u8(_config_delay)
	_udp.put_packet(buf.data_array)

func _send_start(host_char: int, guest_char: int) -> void:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_data(PACKET_MAGIC.to_utf8_buffer())
	buf.put_u8(PACKET_START)
	buf.put_u8(PROTOCOL_VERSION)
	buf.put_u8(host_char)
	buf.put_u8(guest_char)
	buf.put_u8(_config_delay)
	_udp.put_packet(buf.data_array)

func _send_simple(tipo: int) -> void:
	if _udp == null:
		return
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_data(PACKET_MAGIC.to_utf8_buffer())
	buf.put_u8(tipo)
	_udp.put_packet(buf.data_array)

func _send_input_packet() -> void:
	if _udp == null or _session == null:
		return
	_udp.put_packet(_session.make_input_packet())
