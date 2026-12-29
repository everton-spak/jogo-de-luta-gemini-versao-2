class_name StrikeResolver
extends RefCounted

# Resolucao simultanea de hits (correcao aprovada em 2026-12-17).
#
# Problema: a deteccao de contato das hitboxes/hurtboxes roda em
# ordem fixa no fim do tick (SimPhysics, etapa 4; antes eram os
# callbacks de area da engine no flush de fisica). Antes, o primeiro contato
# ja aplicava dano e jogava o defensor pra Hurt, desligando a hitbox
# dele antes do callback dela: LP simultaneo dos dois lados virava
# vitoria limpa de quem processa primeiro (P1), sem trade. No mirror
# Balanced isso dava 95% pro P1 no harness IA x IA.
#
# Agora HurtboxComponent e ThrowHurtboxComponent apenas ENFILEIRAM o
# contato detectado, com snapshot do estado do defensor naquele frame
# (tags, stance, direcao de bloqueio, tech). Nenhuma deteccao muta o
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

	# Trade: strike limpo dos dois lados no mesmo lote.
	# Marcado pra resolucao saber (golpe condicional nao
	# dispara em trade).
	for s in strikes:
		for other in strikes:
			if other != s \
					and other.get("attacker") == s.get("defender") \
					and other.get("defender") == s.get("attacker") \
					and not bool(s.get("is_blocking", false)) \
					and not bool(other.get("is_blocking", false)):
				s["trade"] = true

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
