class_name SimPhysics
extends Node

# Fisica propria em ponto fixo (determinismo etapa 4, ideia do
# DARKLINGS aprovada pelo Everton em 2026-12-21, online como meta).
#
# Substitui o nucleo de fisica da engine (corpo fisico +
# slide da engine + callbacks de area + corpos estaticos de chao/parede)
# por integracao manual e teste de caixas proprio, com posicao e
# velocidade autoritativas em inteiro de ponto fixo:
#
# - Unidade: 1 pixel = SCALE (1024) subpixels. Posicao/velocidade
#   dos lutadores e projeteis vivem em Vector2i (Fighter.sim_pos /
#   sim_vel, HadoukenProjectile.sim_pos / sim_vel); o no Node2D e so
#   exibicao, sincronizado a partir do estado fixo a cada tick.
#   Atribuicoes externas a global_position (teleporte, reset, teste)
#   sao adotadas pro estado fixo no inicio do tick/deteccao.
# - Tick de simulacao: 60 Hz. O deslocamento de um tick e
#   velocidade/60 com resto acumulado por eixo (divisao inteira
#   truncada pra zero, funcao impar: espelhar nega o passo exato),
#   entao a media de longo prazo e exata sem float no caminho.
# - Chao/paredes: AABB do corpo (postura) contra os planos da arena
#   (chao y=1050, paredes internas x=-20/1940, os mesmos limites dos
#   antigos corpos estaticos). Contato zera a componente da velocidade,
#   como o slide fazia; o repouso fica na geometria exata (a engine
#   parava ~0,07px antes por causa do safe margin).
# - Ordem do tick: os dois lutadores decidem (input+FSM) sem mover;
#   este coordenador roda por ultimo (process_physics_priority alta)
#   e integra os DOIS ao mesmo tempo, resolve o pushbox uma vez de
#   forma simetrica e detecta as caixas. Antes o Player1 movia e
#   empurrava antes do Opponent decidir, o que quebrava o espelho
#   em ~0,5px no primeiro contato encostado.
# - Caixas: hitbox/hurtbox/throw/proximity sao AABB inteiras
#   (centro+tamanho em ponto fixo, bordas encostadas nao contam);
#   o projetil mantem o circulo dele com teste circulo-AABB inteiro
#   (e circulo-circulo no clash), pra nao mudar o alcance nos
#   cantos. "Entered/exited" e o diff do conjunto de pares
#   sobrepostos entre ticks, igual ao sinal de area da engine: ligar a caixa
#   ja sobreposta gera entered, desligar gera exited.
#
# O que NAO muda: numeros (gravidade, velocidades, tamanhos de
# caixa, pushbox 110px), frame data, cancel por resultado,
# resolucao simultanea do StrikeResolver (lote deferred no fim do
# frame), quirk de hitstop e a ordem FSM/hitstop dos lutadores.

const SCALE := 1024
const TICK_HZ := 60
const FLOOR_Y := 1050 * SCALE
const WALL_LEFT_X := -20 * SCALE
const WALL_RIGHT_X := 1940 * SCALE
const ARENA_MIN_X := 45 * SCALE
const ARENA_MAX_X := 1875 * SCALE
const PUSHBOX_MIN_DIST := 110 * SCALE
const PUSHBOX_MAX_VERT_DIST := 240 * SCALE

static var _next_projectile_id: int = 1

static func next_projectile_id() -> int:
	var id := _next_projectile_id
	_next_projectile_id += 1
	return id

static func to_fixed(valor: float) -> int:
	return int(round(valor * float(SCALE)))

static func to_float(valor: int) -> float:
	return float(valor) / float(SCALE)

static func vec_to_fixed(v: Vector2) -> Vector2i:
	return Vector2i(to_fixed(v.x), to_fixed(v.y))

static func vec_to_float(v: Vector2i) -> Vector2:
	return Vector2(to_float(v.x), to_float(v.y))

# Passo de integracao de um tick com resto acumulado: devolve
# [deslocamento, novo_resto]. Truncamento pra zero mantem a funcao
# impar (passo(-v) == -passo(v) com resto negado), condicao do
# espelho exato.
static func integrate_axis(vel_fixed: int, resto: int) -> Array:
	var total := resto + vel_fixed
	var passo := total / TICK_HZ
	return [passo, total - passo * TICK_HZ]

# AABB em ponto fixo como [min_x, min_y, max_x, max_y] em
# coordenadas dobradas (2*centro -/+ tamanho), pra tamanho impar
# nao perder meio subpixel. Sobreposicao estrita: encostar na
# borda nao conta, como nas areas da engine.
static func aabb(center_fixed: Vector2i, size_fixed: Vector2i) -> Array:
	return [
		2 * center_fixed.x - size_fixed.x,
		2 * center_fixed.y - size_fixed.y,
		2 * center_fixed.x + size_fixed.x,
		2 * center_fixed.y + size_fixed.y,
	]

static func aabb_overlaps(a: Array, b: Array) -> bool:
	return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]

# Circulo (centro/raio fixos) contra AABB dobrada: ponto mais
# proximo do retangulo ao centro, distancia ao quadrado em inteiro
# (coordenadas dobradas dos dois lados pra nao perder precisao).
static func circle_overlaps_aabb(center_fixed: Vector2i, radius_fixed: int,
		box: Array) -> bool:
	var cx2 := 2 * center_fixed.x
	var cy2 := 2 * center_fixed.y
	var perto_x: int = clampi(cx2, box[0], box[2])
	var perto_y: int = clampi(cy2, box[1], box[3])
	var dx := cx2 - perto_x
	var dy := cy2 - perto_y
	var r2 := 2 * radius_fixed
	return dx * dx + dy * dy <= r2 * r2

static func circles_overlap(c1: Vector2i, r1: int, c2: Vector2i, r2: int) -> bool:
	var dx := c1.x - c2.x
	var dy := c1.y - c2.y
	var r := r1 + r2
	return dx * dx + dy * dy <= r * r

@export var fighter_p1: NodePath
@export var fighter_p2: NodePath

var _p1: Node = null
var _p2: Node = null
# Pares sobrepostos no tick anterior (chave logica -> true). E o
# estado que gera entered/exited; entra no snapshot (etapa 3) pra
# restauracao nao re-disparar contato ja sobreposto.
var overlaps: Dictionary = {}
# Estado de deteccao das caixas capturado no inicio do tick
# (sinal physics_frame, antes dos _physics_process): na engine,
# ligar/desligar a shape durante o tick so valia no passo
# seguinte (hitbox lancada em T conectava em T+1 se ja estava
# sobreposta; desligada no fim do active ainda conectava em T),
# e mudanca entre ticks (deferred/idle) valia no passo seguinte.
# Caixa criada durante o tick (projetil) nao esta no mapa:
# detectavel so no tick seguinte, igual a shape nova na engine.
# Entra no snapshot junto com overlaps.
var detect_states: Dictionary = {}
var _skip_next_begin: bool = false
# True entre o physics_frame e o fim do _physics_process deste
# coordenador (ultimo do tick). O restore do snapshot usa isso
# pra saber se os detect_states restaurados valem pro tick em
# andamento ou pro proximo.
var _in_tick: bool = false

func _ready() -> void:
	# Por ultimo no tick de fisica: depois dos lutadores, dos
	# componentes filhos e dos projeteis.
	process_physics_priority = 100
	_resolve_fighters()
	get_tree().physics_frame.connect(_begin_tick)

func _begin_tick() -> void:
	_in_tick = true
	if _skip_next_begin:
		# Restore de snapshot: o primeiro tick re-simulado usa os
		# detect_states restaurados, nao recaptura do estado logico.
		_skip_next_begin = false
		return
	detect_states = {}
	_resolve_fighters()
	for par in [[_p1, "p1"], [_p2, "p2"]]:
		var f: Node = par[0]
		if not f:
			continue
		for nome in ["HitboxComponent", "HurtboxComponent",
				"ThrowHurtboxComponent", "ProximityBoxComponent"]:
			var caixa = _box_of(f, nome)
			if caixa:
				detect_states[par[1] + "/" + nome] = caixa.is_active()
	var cena := get_parent()
	if cena:
		for child in cena.get_children():
			if child is HadoukenProjectile:
				detect_states["proj:%d/hit" % child.sim_id] = \
					child.hitbox_component().is_active()

func _detect_active(chave: String) -> bool:
	return bool(detect_states.get(chave, false))

func _resolve_fighters() -> void:
	var cena := get_parent()
	if cena == null:
		return
	if _p1 == null and not fighter_p1.is_empty():
		_p1 = cena.get_node_or_null(fighter_p1)
	if _p2 == null and not fighter_p2.is_empty():
		_p2 = cena.get_node_or_null(fighter_p2)
	if _p1 == null:
		_p1 = cena.get_node_or_null("Player1")
	if _p2 == null:
		_p2 = cena.get_node_or_null("Opponent")

func fighters() -> Array:
	_resolve_fighters()
	var out: Array = []
	if _p1:
		out.append(_p1)
	if _p2:
		out.append(_p2)
	return out

func _physics_process(delta: float) -> void:
	var lutadores := fighters()
	if lutadores.size() < 2:
		return
	# time_scale 0 (autoria de caixas) congela a integracao, como o
	# slide com delta 0 fazia. Tick normal = 1 passo de 1/60.
	var passos := int(round(delta * float(TICK_HZ)))
	if passos <= 0:
		_in_tick = false
		return
	for f in lutadores:
		f.integrate_fixed(passos)
	_resolve_pushbox(lutadores[0], lutadores[1])
	for f in lutadores:
		f.after_integration()
	_detect_contacts(lutadores[0], lutadores[1])
	_in_tick = false

# Pushbox simetrico: os dois se afastam metade/metade (teto nos
# dois lados quando o overlap e impar em subpixel, pra separacao
# fechar sem favorecer um lado), respeitando os limites da arena;
# quem esta no canto transfere o resto pro outro. Quem cai do ar
# em cima da cabeca do outro escorrega sozinho pro lado, como antes.
func _resolve_pushbox(a: Node, b: Node) -> void:
	if not a.is_ready_to_fight() or not b.is_ready_to_fight():
		return
	for f in [a, b]:
		var fsm = f.get("root_fsm")
		if fsm:
			var tags: Array = fsm.get_tags()
			if "Invincible" in tags or "Dodge" in tags or "KO" in tags:
				return
	var dy: int = absi(a.sim_pos.y - b.sim_pos.y)
	if dy >= PUSHBOX_MAX_VERT_DIST:
		return
	var dx: int = a.sim_pos.x - b.sim_pos.x
	var overlap: int = PUSHBOX_MIN_DIST - absi(dx)
	if overlap <= 0:
		return
	var dir_a: int = signi(dx)
	if dir_a == 0:
		# Mesmo x: cada um sai pro lado contrario ao que encara
		# (espelho nega os dois facings, entao nega a saida).
		var fc = a.get_component("FacingComponent")
		dir_a = -int(fc.current_facing) if fc and fc.current_facing != 0.0 else -1
	var a_cai: bool = not a.is_on_floor() and a.sim_vel.y >= 0
	var b_cai: bool = not b.is_on_floor() and b.sim_vel.y >= 0
	if a_cai and not b_cai:
		_move_x_clamped(a, dir_a * overlap)
	elif b_cai and not a_cai:
		_move_x_clamped(b, -dir_a * overlap)
	else:
		var metade: int = (overlap + 1) / 2
		var aplicado_a: int = _move_x_clamped(a, dir_a * metade)
		var aplicado_b: int = _move_x_clamped(b, -dir_a * metade)
		# Canto: quem nao conseguiu andar transfere o resto.
		if aplicado_a < metade:
			_move_x_clamped(b, -dir_a * (metade - aplicado_a))
		if aplicado_b < metade:
			_move_x_clamped(a, dir_a * (metade - aplicado_b))
	a.sync_node_from_sim()
	b.sync_node_from_sim()

func _move_x_clamped(f: Node, delta_x: int) -> int:
	var antes: int = f.sim_pos.x
	f.sim_pos.x = clampi(antes + delta_x, ARENA_MIN_X, ARENA_MAX_X)
	return absi(f.sim_pos.x - antes)

# ============================================================
# Deteccao de caixas (entered/exited por diff de pares)
# ============================================================

func _box_of(fighter: Node, nome: String) -> Node:
	return fighter.get_component(nome) if fighter else null

func _detect_contacts(p1: Node, p2: Node) -> void:
	for f in [p1, p2]:
		f.sync_sim_from_node()
	var projeteis: Array = []
	var cena := get_parent()
	if cena:
		for child in cena.get_children():
			if child is HadoukenProjectile and child.is_active():
				child.sync_sim_from_node()
				projeteis.append(child)

	var atuais: Dictionary = {}
	var eventos: Array = [] # [chave, tipo, dados...] so dos entered
	# Proximity e hitbox dos dois lados.
	for par in [[p1, p2, "p1", "p2"], [p2, p1, "p2", "p1"]]:
		var atk: Node = par[0]
		var def: Node = par[1]
		var atk_id: String = par[2]
		var def_id: String = par[3]
		var prox = _box_of(atk, "ProximityBoxComponent")
		var hurt = _box_of(def, "HurtboxComponent")
		if prox and hurt and _detect_active(atk_id + "/ProximityBoxComponent") \
				and _detect_active(def_id + "/HurtboxComponent") \
				and aabb_overlaps(prox.world_aabb(), hurt.world_aabb()):
			var chave := "prox:%s>%s" % [atk_id, def_id]
			atuais[chave] = true
			if not overlaps.has(chave):
				eventos.append(["prox_enter", atk, def])
		var hit = _box_of(atk, "HitboxComponent")
		if hit and _detect_active(atk_id + "/HitboxComponent"):
			for alvo in [["hurt", hurt, "HurtboxComponent"],
					["throw", _box_of(def, "ThrowHurtboxComponent"),
						"ThrowHurtboxComponent"]]:
				var caixa = alvo[1]
				if caixa and _detect_active(def_id + "/" + alvo[2]) \
						and aabb_overlaps(
						hit.world_aabb(), caixa.world_aabb()):
					var chave2 := "hb:%s>%s:%s" % [atk_id, alvo[0], def_id]
					atuais[chave2] = true
					if not overlaps.has(chave2):
						eventos.append(["hit_enter", atk, def, hit, caixa])
	# Projeteis contra hurtbox e contra projetil de outro dono.
	for proj in projeteis:
		if not _detect_active("proj:%d/hit" % proj.sim_id):
			continue
		for par in [[p1, "p1"], [p2, "p2"]]:
			var def2: Node = par[0]
			if proj.owner_fighter() == def2:
				continue
			var hurt2 = _box_of(def2, "HurtboxComponent")
			if hurt2 and _detect_active(par[1] + "/HurtboxComponent") \
					and circle_overlaps_aabb(
					proj.hit_center_fixed(), proj.hit_radius_fixed(),
					hurt2.world_aabb()):
				var chave3 := "proj:%d>hurt:%s" % [proj.sim_id, par[1]]
				atuais[chave3] = true
				if not overlaps.has(chave3):
					eventos.append(["proj_enter", proj, def2, hurt2])
	for i in projeteis.size():
		for j in range(i + 1, projeteis.size()):
			var a: Node = projeteis[i]
			var b: Node = projeteis[j]
			if a.owner_fighter() == b.owner_fighter():
				continue
			if not _detect_active("proj:%d/hit" % a.sim_id) \
					or not _detect_active("proj:%d/hit" % b.sim_id):
				continue
			if circles_overlap(a.hit_center_fixed(), a.hit_radius_fixed(),
					b.hit_center_fixed(), b.hit_radius_fixed()):
				var chave4 := "proj:%d>proj:%d" % [
					mini(a.sim_id, b.sim_id), maxi(a.sim_id, b.sim_id)]
				atuais[chave4] = true
				if not overlaps.has(chave4):
					eventos.append(["clash_enter", a, b])

	# Exited de proximity (unico exited com efeito de gameplay).
	for chave in overlaps:
		if atuais.has(chave):
			continue
		if String(chave).begins_with("prox:"):
			var lados := String(chave).substr(5).split(">")
			var dono: Node = p1 if lados[0] == "p1" else p2
			var prox2 = _box_of(dono, "ProximityBoxComponent")
			if prox2:
				prox2.set_target_near(null)
	overlaps = atuais

	# Entered na ordem: proximity, golpes corpo a corpo, projeteis.
	# Dentro do mesmo tipo, a ordem de montagem acima (p1 depois p2)
	# e fixa; a resolucao simultanea do StrikeResolver e quem
	# garante trade/throw-cancel, nao esta ordem.
	for tipo in ["prox_enter", "hit_enter", "proj_enter", "clash_enter"]:
		for ev in eventos:
			if ev[0] != tipo:
				continue
			match tipo:
				"prox_enter":
					var prox3 = _box_of(ev[1], "ProximityBoxComponent")
					if prox3:
						prox3.set_target_near(ev[2])
				"hit_enter":
					_dispatch_hit(ev[3], ev[4])
				"proj_enter":
					_dispatch_projectile(ev[1], ev[3])
				"clash_enter":
					ev[1]._on_hit()
					ev[2]._on_hit()

func _dispatch_hit(hit: Node, caixa: Node) -> void:
	# Mesmo contrato dos callbacks antigos: a hitbox confirma
	# (hitstop/cancel/_hit_targets) e a caixa do defensor enfileira
	# no StrikeResolver com snapshot. Par incompativel (strike na
	# throw box ou throw na hurtbox) nao faz nada, como antes.
	var centro_hit: Vector2 = hit.world_center()
	var centro_alvo: Vector2 = caixa.world_center()
	var contato: Vector2 = (centro_hit + centro_alvo) * 0.5
	hit.handle_contact(caixa, contato)
	if hit.is_throw:
		if caixa is ThrowHurtboxComponent:
			caixa.enqueue_contact(hit)
	elif caixa is HurtboxComponent:
		caixa.enqueue_contact(hit, centro_hit, centro_hit.x)

func _dispatch_projectile(proj: Node, hurt: Node) -> void:
	var hit = proj.hitbox_component()
	if hit == null:
		return
	var centro: Vector2 = vec_to_float(proj.hit_center_fixed())
	hurt.enqueue_contact(hit, centro, centro.x, proj)
	proj._on_contact_fighter(hurt.fighter)
