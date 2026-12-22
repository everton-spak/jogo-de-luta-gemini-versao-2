extends SceneTree
# Determinismo etapa 5 (ideia do DARKLINGS, aprovada pelo Everton
# em 2026-12-21, online como meta): rollback online.
# Provas:
# A) Passo manual da sessao == tick de fisica da engine: mesma
#    sequencia de inputs (bitmask) nos dois, hash identico frame
#    a frame por 1000 frames de luta (golpes, projétil, throw,
#    hitstop incluidos; HP final confere que houve combate).
# B) Dois pares logicos (duas cenas, duas sessoes) trocando
#    pacotes de verdade (make_input_packet/receive_packet) com
#    latencia artificial de 6-10 frames com jitter e input
#    delay 2: predicao erra, rollback corrige, e o hash
#    confirmado dos dois lados e identico em todos os frames e
#    igual ao de uma referencia lockstep sem latencia.
# C) Input delay respeitado (input do tick t so vale no frame
#    t+delay) e stall: sem input remoto alem da janela a sessao
#    para de avancar em vez de divergir, e retoma ao receber.
# D) Desync injetado (hash adulterado no pacote) e detectado e
#    reportado, com a sessao travada — nao silencioso.
# E) Transporte real em loopback UDP 127.0.0.1: dois
#    OnlineMatch no mesmo processo, handshake host/guest e
#    partida com hash confirmado igual. Isso prova loopback;
#    online entre maquinas diferentes NAO e provado aqui
#    (depende de rede/NAT/port forwarding, ver OnlineMatch).
# Rode com --fixed-fps pra simular rapido:
# godot --headless --fixed-fps 60 --path . --script res://tests/test_rollback.gd
const SessionScript := preload("res://components/game/RollbackSession.gd")
const StateHashScript := preload("res://components/game/StateHash.gd")

const L := SessionScript.BIT_LEFT
const R := SessionScript.BIT_RIGHT
const U := SessionScript.BIT_UP
const D := SessionScript.BIT_DOWN
const LP := SessionScript.BIT_PUNCH_LIGHT
const HP := SessionScript.BIT_PUNCH_HEAVY
const LK := SessionScript.BIT_KICK_LIGHT
const HK := SessionScript.BIT_KICK_HEAVY

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

# Streams roteirizados de inputs (segmentos [frames, mask]).
func stream_p1() -> Array:
	var seg := [
		[50, 0], [80, R], [2, LP], [18, 0], [2, D | LP], [18, 0],
		[20, R], [2, HP], [25, 0],
		[6, D], [6, D | R], [2, R | LP], [50, 0], # hadouken
		[40, L], [30, R], [2, LK | HP], [40, 0], # throw
		[2, LP | LK], [10, R], [2, HK], [30, 0], # dash + HK
		[4, R], [4, D], [2, D | R | LP], [60, 0], # shoryuken
		[6, D], [6, D | L], [2, L | LK], [60, 0], # tatsumaki
		[20, U | R], [2, HP], [60, 0],
		[70, L], [2, R | HP], [60, 0],
		[60, R], [2, LP], [14, 0], [2, LP], [14, 0], [2, D | HK],
		[40, 0], [50, R], [2, HP], [50, 0],
		[6, D], [6, D | R], [2, R | HP], [70, 0],
		[80, R], [2, LK | HP], [60, 0],
	]
	return _expand(seg, 1200)

func stream_p2() -> Array:
	# Zoner de P2 (encara pra esquerda): L = frente, R = tras.
	var seg := [
		[55, 0], [80, L], [2, LP], [20, 0], [2, D | LK], [20, 0],
		[70, R], [2, L | LP], [60, 0], # charge blast
		[50, L], [2, HP], [30, 0],
		[70, D], [2, U | LK], [60, 0], # charge flash
		[60, L], [2, LK | HP], [50, 0], # throw
		[40, R], [2, LP | LK], [10, L], [2, HK], [40, 0],
		[6, D], [6, D | L], [2, L | LP], [60, 0],
		[70, R], [2, L | HP], [70, 0], # blast forte
		[20, U | L], [2, HK], [60, 0],
		[80, L], [2, LP], [14, 0], [2, D | LP], [30, 0],
		[70, D], [2, U | HK], [70, 0],
		[90, L], [2, HP], [60, 0],
	]
	return _expand(seg, 1200)

func _expand(seg: Array, tamanho: int) -> Array:
	var out: Array = []
	for par in seg:
		for i in int(par[0]):
			out.append(int(par[1]))
	while out.size() < tamanho:
		out.append(0)
	return out.slice(0, tamanho)

func spawn_scene() -> Dictionary:
	var cena = load("res://scenes/cenario.tscn").instantiate()
	root.add_child(cena)
	await physics_frame
	await physics_frame
	await physics_frame
	await process_frame
	return {"cena": cena, "mm": cena.get_node("MatchManager")}

func free_scene(cena: Node) -> void:
	# Desliga callbacks antes de liberar: componente com referencia
	# pro lutador liberado gera script error no tick seguinte.
	cena.process_mode = Node.PROCESS_MODE_DISABLED
	cena.queue_free()
	await physics_frame
	await physics_frame

func hp_total(mm) -> int:
	var h1 = mm.fighter_p1.get_component("HealthComponent")
	var h2 = mm.fighter_p2.get_component("HealthComponent")
	return int(h1.current_health) + int(h2.current_health)

# Probe: captura o hash no idle depois do tick de fisica, com o
# flush de fim de frame feito a mao — o mesmo ponto logico em
# que a sessao calcula o hash do frame.
class Probe:
	extends Node
	var mm = null
	var recording: bool = false
	var hashes: Array = []
	var limite: int = 0
	func _process(_delta: float) -> void:
		if not recording or hashes.size() >= limite:
			return
		StrikeResolver.resolve_all()
		if mm and mm._ko_pending:
			mm._resolve_ko_round_end()
		hashes.append(StateHashScript.snapshot_hash(mm))

func _init() -> void:
	var s1 := stream_p1()
	var s2 := stream_p2()
	var n := 1000

	# ============================================================
	# A) Passo manual == tick da engine
	# ============================================================
	var a := await spawn_scene()
	var mm_a = a["mm"]
	mm_a.start_online_match(0, 1)
	SimClock.enable_virtual(0)
	var probe := Probe.new()
	probe.mm = mm_a
	probe.limite = n
	root.add_child(probe)
	SessionScript.apply_mask(mm_a.fighter_p1, s1[0], 0)
	SessionScript.apply_mask(mm_a.fighter_p2, s2[0], 0)
	await physics_frame # sinal do tick 0 (sequencias/begin)
	probe.recording = true
	for f in range(1, n):
		await physics_frame # tick f-1 rodou; sinal do tick f
		SimClock.advance(1.0 / 60.0)
		SessionScript.apply_mask(mm_a.fighter_p1, s1[f], s1[f - 1])
		SessionScript.apply_mask(mm_a.fighter_p2, s2[f], s2[f - 1])
	await physics_frame # tick n-1 rodou
	await process_frame
	probe.recording = false
	var hashes_engine: Array = probe.hashes.duplicate()
	var hp_engine := hp_total(mm_a)
	check(hashes_engine.size() == n,
		"engine: %d hashes capturados" % hashes_engine.size())
	probe.queue_free()
	await free_scene(a["cena"])

	var b := await spawn_scene()
	var mm_b = b["mm"]
	mm_b.start_online_match(0, 1)
	var sessao_manual = SessionScript.new()
	sessao_manual.start(mm_b, 1, 0, 16)
	var hashes_manual: Array = []
	for f in n:
		sessao_manual.receive_remote_input(f, s2[f])
		sessao_manual.advance(s1[f])
		hashes_manual.append(sessao_manual.hash_at(f))
	check(hashes_manual == hashes_engine,
		"passo manual == tick da engine: hash identico em %d frames" % n)
	if hashes_manual != hashes_engine:
		for f in n:
			if hashes_manual[f] != hashes_engine[f]:
				print("  primeira divergencia no frame ", f,
					" manual=", hashes_manual[f], " engine=", hashes_engine[f])
				break
	check(hp_total(mm_b) == hp_engine,
		"HP final igual manual/engine (%d)" % hp_engine)
	check(hp_engine < 1950 or mm_b.p1_wins + mm_b.p2_wins > 0,
		"houve combate de verdade (HP total %d, vitorias %d-%d)"
		% [hp_engine, mm_b.p1_wins, mm_b.p2_wins])
	var stats_manual: Dictionary = sessao_manual.stats()
	print("  custo medio: passo %.3f ms, capture %.3f ms, restore %.3f ms"
		% [stats_manual["avg_step_ms"], stats_manual["avg_capture_ms"],
			stats_manual["avg_restore_ms"]])
	check(float(stats_manual["avg_capture_ms"]) < 8.0,
		"capture do anel < 8 ms em media (%.3f ms; serializavel era ~81 ms)"
		% float(stats_manual["avg_capture_ms"]))
	sessao_manual.stop()
	await free_scene(b["cena"])

	# ============================================================
	# B) Dois pares com latencia/jitter via pacotes
	# ============================================================
	var delay := 2
	var ticks := 1000
	var flush := 40
	# Referencia lockstep (sem latencia, mesmos inputs verdadeiros)
	var ref := await spawn_scene()
	var mm_ref = ref["mm"]
	mm_ref.start_online_match(0, 1)
	var sessao_ref = SessionScript.new()
	sessao_ref.start(mm_ref, 1, delay, 16)
	for t in ticks + flush:
		var mask_local: int = s1[t] if t < ticks else 0
		var mask_remoto: int = s2[t] if t < ticks else 0
		sessao_ref.receive_remote_input(t + delay, mask_remoto)
		sessao_ref.advance(mask_local)

	var pa := await spawn_scene()
	var pb := await spawn_scene()
	var mm_pa = pa["mm"]
	var mm_pb = pb["mm"]
	mm_pa.start_online_match(0, 1)
	mm_pb.start_online_match(0, 1)
	var peer_a = SessionScript.new() # host/P1, local = s1
	var peer_b = SessionScript.new() # guest/P2, local = s2
	peer_a.start(mm_pa, 1, delay, 16)
	peer_b.start(mm_pb, 2, delay, 16)
	# Fila de pacotes em transito: [tick_entrega, destino, bytes]
	var em_transito: Array = []
	for t in ticks + flush:
		# Entrega o que venceu (latencia 6-10 frames com jitter).
		var restantes: Array = []
		for item in em_transito:
			if int(item[0]) <= t:
				if item[1] == "a":
					peer_a.receive_packet(item[2])
				else:
					peer_b.receive_packet(item[2])
			else:
				restantes.append(item)
		em_transito = restantes
		peer_a.advance(s1[t] if t < ticks else 0)
		peer_b.advance(s2[t] if t < ticks else 0)
		var latencia := 6 + (t * 7) % 5
		em_transito.append([t + latencia, "b", peer_a.make_input_packet()])
		em_transito.append([t + latencia, "a", peer_b.make_input_packet()])
	# Drena o resto sem avancar (so entrega).
	for item in em_transito:
		if item[1] == "a":
			peer_a.receive_packet(item[2])
		else:
			peer_b.receive_packet(item[2])
	var stats_a: Dictionary = peer_a.stats()
	var stats_b: Dictionary = peer_b.stats()
	print("  peer A: ", stats_a)
	print("  peer B: ", stats_b)
	check(not peer_a.desynced and not peer_b.desynced,
		"latencia/jitter: nenhum desync nos dois pares")
	check(int(stats_a["rollbacks"]) > 0 and int(stats_b["rollbacks"]) > 0,
		"rollback aconteceu dos dois lados (A %d, B %d)"
		% [stats_a["rollbacks"], stats_b["rollbacks"]])
	check(int(stats_a["mispredictions"]) > 0
		and int(stats_b["mispredictions"]) > 0,
		"predicao errada corrigida (A %d, B %d)"
		% [stats_a["mispredictions"], stats_b["mispredictions"]])
	check(int(stats_a["max_rollback_depth"]) <= 16
		and int(stats_b["max_rollback_depth"]) <= 16,
		"profundidade maxima dentro da janela (A %d, B %d)"
		% [stats_a["max_rollback_depth"], stats_b["max_rollback_depth"]])
	var confirmado := mini(peer_a.confirmed_frame, peer_b.confirmed_frame)
	check(confirmado > 900,
		"frames confirmados apos flush: %d" % confirmado)
	var hashes_iguais := true
	for f in confirmado + 1:
		if peer_a.hash_at(f) != peer_b.hash_at(f):
			hashes_iguais = false
			print("  divergencia confirmada no frame ", f)
			break
	check(hashes_iguais,
		"hash confirmado identico dos dois lados em %d frames" % (confirmado + 1))
	check(peer_a.hash_at(confirmado) == sessao_ref.hash_at(confirmado),
		"hash confirmado == referencia lockstep sem latencia (frame %d)"
		% confirmado)
	check(peer_a.snapshot_count() <= 17 and peer_b.snapshot_count() <= 17,
		"anel de snapshots podado (A %d, B %d, janela 16)"
		% [peer_a.snapshot_count(), peer_b.snapshot_count()])
	check(float(stats_a["avg_capture_ms"]) < 8.0
		and float(stats_a["avg_restore_ms"]) < 8.0,
		"custo medio capture/restore A: %.3f/%.3f ms"
		% [stats_a["avg_capture_ms"], stats_a["avg_restore_ms"]])

	# ============================================================
	# D) Desync injetado via pacote adulterado
	# ============================================================
	var desync_visto: Array = []
	peer_a.desync_detected.connect(
		func(frame, lh, rh): desync_visto.append([frame, lh, rh]))
	var pacote: PackedByteArray = peer_b.make_input_packet()
	# Hash do confirmado fica depois de magic+tipo+latest+qtd+masks+confirmado.
	var qtd := int(pacote[9])
	var offset_hash := 14 + qtd
	pacote[offset_hash] = pacote[offset_hash] ^ 0xFF
	peer_a.receive_packet(pacote)
	check(peer_a.desynced and desync_visto.size() == 1,
		"desync injetado detectado e reportado (frame %s)"
		% (str(desync_visto[0][0]) if desync_visto else "?"))
	check(not peer_a.advance(0),
		"sessao em desync nao avanca mais (erro reportado, nao silencioso)")
	peer_a.stop()
	peer_b.stop()
	sessao_ref.stop()
	await free_scene(pa["cena"])
	await free_scene(pb["cena"])
	await free_scene(ref["cena"])

	# ============================================================
	# C) Input delay + stall de janela
	# ============================================================
	var c := await spawn_scene()
	var mm_c = c["mm"]
	mm_c.start_online_match(0, 1)
	var sessao_delay = SessionScript.new()
	sessao_delay.start(mm_c, 1, 3, 16)
	sessao_delay.advance(R)
	check(int(sessao_delay._used_local.get(0, -1)) == 0
		and int(sessao_delay._local_inputs.get(3, -1)) == R,
		"input delay: amostrado no tick 0 so vale no frame 3")
	sessao_delay.stop()
	mm_c.start_online_match(0, 1)
	var sessao_stall = SessionScript.new()
	sessao_stall.start(mm_c, 1, 0, 8)
	var avancou := true
	for t in 40:
		avancou = sessao_stall.advance(0)
	check(not avancou and sessao_stall.current_frame <= 10,
		"stall: sem input remoto a sessao para na janela (frame %d)"
		% sessao_stall.current_frame)
	check(sessao_stall.snapshot_count() <= 9,
		"stall: anel limitado (%d snapshots)" % sessao_stall.snapshot_count())
	for f in 60:
		sessao_stall.receive_remote_input(f, 0)
	check(sessao_stall.advance(0),
		"stall: retoma quando o input remoto chega")
	check(not sessao_stall.desynced, "stall nao vira desync")
	sessao_stall.stop()
	await free_scene(c["cena"])

	# ============================================================
	# E) Loopback UDP real (127.0.0.1, mesmo processo)
	# ============================================================
	var ha := await spawn_scene()
	var hb := await spawn_scene()
	var mm_ha = ha["mm"]
	var mm_hb = hb["mm"]
	var online_a = mm_ha._online
	var online_b = mm_hb._online
	online_a.set_physics_process(false)
	online_b.set_physics_process(false)
	var tick_a := [0]
	var tick_b := [0]
	online_a.local_mask_provider = func() -> int:
		var t: int = tick_a[0]
		tick_a[0] += 1
		return s1[t] if t < s1.size() else 0
	online_b.local_mask_provider = func() -> int:
		var t: int = tick_b[0]
		tick_b[0] += 1
		return s2[t] if t < s2.size() else 0
	check(online_a.host(17777), "loopback: host abriu UDP 17777")
	check(online_b.join("127.0.0.1", 17777), "loopback: guest discou")
	var iteracoes := 0
	while (online_a.state != online_a.OnlineState.PLAYING
			or online_b.state != online_b.OnlineState.PLAYING) \
			and iteracoes < 240:
		online_a.tick()
		online_b.tick()
		OS.delay_msec(2)
		await process_frame
		iteracoes += 1
	check(online_a.state == online_a.OnlineState.PLAYING
		and online_b.state == online_b.OnlineState.PLAYING,
		"loopback: handshake host/guest completou (%d iteracoes)" % iteracoes)
	for t in 420:
		online_a.tick()
		online_b.tick()
		OS.delay_msec(1)
		await process_frame
	var sess_a = online_a.session()
	var sess_b = online_b.session()
	print("  loopback A: ", sess_a.stats() if sess_a else {})
	print("  loopback B: ", sess_b.stats() if sess_b else {})
	check(sess_a != null and sess_b != null
		and sess_a.current_frame > 300 and sess_b.current_frame > 300,
		"loopback: partida avancou (A frame %d, B frame %d)"
		% [sess_a.current_frame if sess_a else -1,
			sess_b.current_frame if sess_b else -1])
	var conf_loop := mini(sess_a.confirmed_frame, sess_b.confirmed_frame) \
		if sess_a and sess_b else -1
	check(conf_loop > 250,
		"loopback: frames confirmados %d" % conf_loop)
	check(conf_loop >= 0
		and sess_a.hash_at(conf_loop) == sess_b.hash_at(conf_loop)
		and not sess_a.desynced and not sess_b.desynced,
		"loopback: hash confirmado igual, sem desync")
	online_a.disconnect_match("fim do teste")
	for t in 30:
		online_b.tick()
		OS.delay_msec(1)
		await process_frame
	check(not mm_ha.online_active and not mm_hb.online_active,
		"loopback: desconexao limpa dos dois lados (BYE recebido)")
	online_b.disconnect_match("")
	await free_scene(ha["cena"])
	await free_scene(hb["cena"])

	SimClock.disable_virtual()
	print("TESTE ROLLBACK: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
