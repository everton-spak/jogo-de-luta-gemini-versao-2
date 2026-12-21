class_name StrikeResolver
extends RefCounted

# Resolucao simultanea de hits (correcao aprovada em 2026-12-17).
#
# Problema: os callbacks area_entered das hitboxes/hurtboxes rodam em
# ordem de cena durante o flush de fisica. Antes, o primeiro callback
# ja aplicava dano e jogava o defensor pra Hurt, desligando a hitbox
# dele antes do callback dela: LP simultaneo dos dois lados virava
# vitoria limpa de quem processa primeiro (P1), sem trade. No mirror
# Balanced isso dava 95% pro P1 no harness IA x IA.
#
# Agora HurtboxComponent e ThrowHurtboxComponent apenas ENFILEIRAM o
# contato detectado, com snapshot do estado do defensor naquele frame
# (tags, stance, direcao de bloqueio, tech). Nenhum callback muta o
# oponente, entao todos os contatos do mesmo frame de fisica entram
# na fila. A resolucao roda deferred, no fim do mesmo frame, depois
# que os dois lutadores atualizaram.
#
# Regras explicitas do lote simultaneo:
# - Strike x strike: trade de verdade, os dois tomam o golpe (dano,
#   hitstun, hit-confirm). Se os dois zerarem a vida, double KO:
#   o MatchManager ja trata como empate ("DOUBLE K.O.!"), sem round
#   pra ninguem.
# - Strike x throw no mesmo frame: o strike vence. Se o defensor do
#   throw conecta um strike limpo (nao bloqueado) no arremessador no
#   mesmo frame, o throw e cancelado (o arremessador apanha).
# - Throw x throw no mesmo frame: os dois escapam (throw tech dos
#   dois lados), sem dano.
# - Throw sozinho: grab ou throw tech por input, como antes.
# - Bloqueio e decidido pelo snapshot da deteccao: bloquear nao vira
#   hit porque o outro golpe resolveu antes no lote.
# - Alvo invencivel/KO no momento da deteccao continua absorvendo o
#   golpe sem efeito (nem entra na fila); projétil nao e consumido.

static var _queue: Array = []
static var _scheduled: bool = false

# Supressao de area_entered duplicado na restauracao de snapshot
# (determinismo etapa 3, ver StateSnapshot): par de Area2D que ja
# estava sobreposto no snapshot, mas nao estava antes de
# restaurar, geraria um area_entered novo na fisica e a hurtbox
# enfileiraria o mesmo golpe duas vezes. O StateSnapshot registra
# os pares aqui; a supressao vale pros callbacks dos dois lados
# do par (hitbox e hurtbox recebem o mesmo area_entered) e expira
# em poucos frames. Fora de restauracao o mapa fica vazio.
static var _suppress_entries: Dictionary = {}

static func suppress_restore_entry(area_a: Area2D, area_b: Area2D,
		expiry_frame: int) -> void:
	_suppress_entries["%d|%d" % [area_a.get_instance_id(),
		area_b.get_instance_id()]] = expiry_frame

static func clear_suppressed_entries() -> void:
	_suppress_entries.clear()

static func should_suppress_entry(area_a: Area2D, area_b: Area2D) -> bool:
	if area_a == null or area_b == null or _suppress_entries.is_empty():
		return false
	var now := Engine.get_physics_frames()
	for key in ["%d|%d" % [area_a.get_instance_id(), area_b.get_instance_id()],
			"%d|%d" % [area_b.get_instance_id(), area_a.get_instance_id()]]:
		if _suppress_entries.has(key) \
				and now <= int(_suppress_entries[key]):
			return true
	return false

static func enqueue(entry: Dictionary) -> void:
	_queue.append(entry)
	if not _scheduled:
		_scheduled = true
		resolve_all.call_deferred()

static func pending_count() -> int:
	return _queue.size()

# Resolve o lote inteiro. Publico pra teste poder forcar a resolucao
# sem esperar o deferred; no jogo roda via call_deferred.
static func resolve_all() -> void:
	_scheduled = false
	if _queue.is_empty():
		return
	var batch: Array = _queue
	_queue = []

	var strikes: Array = []
	var throws: Array = []
	for entry in batch:
		if String(entry.get("kind", "")) == "throw":
			throws.append(entry)
		else:
			strikes.append(entry)

	# Throw x throw simultaneo: os dois escapam.
	for t in throws:
		for other in throws:
			if other != t and other.get("attacker") == t.get("defender") \
					and other.get("defender") == t.get("attacker"):
				t["force_tech"] = true

	# Strike limpo no arremessador no mesmo frame cancela o throw.
	for t in throws:
		for s in strikes:
			if s.get("defender") == t.get("attacker") \
					and s.get("attacker") == t.get("defender") \
					and not bool(s.get("is_blocking", false)):
				t["cancelled"] = true

	# Strikes primeiro (trade resolve os dois lados), throws depois.
	for s in strikes:
		var hurtbox = s.get("hurtbox")
		if hurtbox and is_instance_valid(hurtbox) \
				and hurtbox.has_method("resolve_queued_strike"):
			hurtbox.resolve_queued_strike(s)
	for t in throws:
		if bool(t.get("cancelled", false)):
			continue
		var throwbox = t.get("throwbox")
		if throwbox and is_instance_valid(throwbox) \
				and throwbox.has_method("resolve_queued_throw"):
			throwbox.resolve_queued_throw(t)
