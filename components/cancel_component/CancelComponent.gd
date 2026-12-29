class_name CancelComponent
extends Component

# Emitido quando um golpe conecta (hit-confirm), com o nome do estado do
# golpe. Consumido pelos Combo Trials do treino (MatchManager, F9).
signal hit_confirmed(move_name: String)

# Autoridade GERAL sobre a LEGALIDADE de cancelamento entre estados.
# Divisão de responsabilidade:
#   - StateMachine = MECÂNICA (achar o leaf ativo + simular o leaf-alvo da query).
#   - CancelComponent = POLÍTICA ("essa transição é permitida AGORA?").
#
# É de propósito geral: vale pra TODA transição dirigida por input (movimento,
# normais, specials, supers). Não é exclusivo de nenhuma mecânica — por isso NÃO
# fica no SpecialMechanicComponent (que é só motion move) nem no AttackComponent
# (que executa um golpe por vez).
#
# A StateMachine chama can_cancel() pra decidir, e register_cancel() depois de
# confirmar a transição (pra contabilizar a rota do combo).
#
# Camadas de regra (avaliadas em can_cancel, da mais barata pra mais cara):
#   1. Neutro       — de tier 0 (Idle/Walk/Jump/...) libera qualquer coisa.
#   2. Janela       — dentro de um golpe, só cancela na fase permitida.
#   3. Hierarquia   — tier do alvo > tier atual (normal→special→super).
#   4. Gatling      — cadeia de normais por força (light→light) quando habilitado.
#   5. Self-cancel  — mesmo golpe, se can_cancel_self (rapid fire).
#   6. Hit confirm  — special/super só cancelam se o golpe atual conectou.
#                    (rastreado intrinsecamente via signal HitboxComponent.attack_connected)
#   7. Rota de combo — limite de special-cancels por combo (reset no neutro).
#   8. Resultado    — listas whiff/block/hit/neutral dizem quais categorias de
#                    regra valem em cada resultado de contato (etapa 1 do
#                    cancel por resultado, ideia do Castagne). As listas
#                    padrao reproduzem exatamente as regras acima; excecao
#                    por golpe (ex.: cancela no hit mas nao no block) e etapa
#                    futura, uma de cada vez, com decisao do Everton.
#   9. Golpes usados — a sequencia registra os golpes ja executados e bloqueia
#                    repetir um deles fora do self-cancel permitido (anti-loop
#                    do Castagne, sem depender so do limite de special-cancels).

@export_group("Janela de Cancelamento")
# Em qual fase do golpe ATUAL um cancel é permitido. Em jogos reais raramente se
# cancela no startup; default deixa tudo true pra preservar o comportamento atual.
@export var allow_cancel_in_startup: bool = true
@export var allow_cancel_in_active: bool = true
@export var allow_cancel_in_recovery: bool = true

@export_group("Hit Confirm")
# Se true, cancelar um golpe em special/super (tier ≥3) exige que ele tenha
# CONECTADO. Rastreado intrinsecamente: o CancelComponent escuta o signal
# `attack_connected` do HitboxComponent e marca _hit_confirmed=true. Reseta a
# cada novo ataque (em register_cancel) e ao voltar pro neutro.
# OBS: hits do hitbox principal chegam pelo signal attack_connected. Hits de
# projétil chegam por HadoukenProjectile._on_hit(true), que chama confirm_hit()
# no CancelComponent do dono quando conecta num lutador.
@export var require_hit_to_special_cancel: bool = false

@export_group("Gatling (cadeia de normais)")
# Habilita encadear normais de mesma força (ex: jab→jab, jab→short), que a regra
# de tier estrita bloquearia. light→heavy já é permitido pela hierarquia (2>1).
@export var enable_gatling: bool = false

@export_group("Rota de Combo")
# 0 = ilimitado. Limita quantos special-cancels (alvo tier ≥3) por combo.
@export var max_special_cancels_per_combo: int = 0

@export_group("Cancel por Resultado (etapa 1)")
# Categorias de regra liberadas em cada resultado de contato do golpe ATUAL:
#   "tier"    — hierarquia de tier (normal->special->super)
#   "gatling" — cadeia de normais de mesma forca (se enable_gatling)
#   "self"    — self-cancel do mesmo golpe (se can_cancel_self)
#   "special" — special/super pode sair neste resultado quando
#               require_hit_to_special_cancel esta ligado (hit-confirm).
# Padrao = comportamento historico: tier/gatling/self valem em qualquer
# resultado (whiff inclusive) e o hit-confirm de special vale no contato
# (hit OU block, como o signal attack_connected sempre confirmou).
# "neutral" e o resultado fora de golpe (tier 0 libera tudo, camada 1).
@export var cancel_lists_by_result: Dictionary = {
	"whiff": ["tier", "gatling", "self"],
	"block": ["tier", "gatling", "self", "special"],
	"hit": ["tier", "gatling", "self", "special"],
	"neutral": ["tier", "gatling", "self", "special"],
}
# Anti-loop: bloqueia cancelar para um golpe ja executado nesta sequencia,
# fora do self-cancel permitido (mesmo golpe com can_cancel_self).
@export var block_reused_moves_in_sequence: bool = true

# Cadeia de gatling por strength_dim. Só usado quando enable_gatling = true.
const GATLING := {
	"light": ["light"],
	"heavy": [],
}

const TIER_SPECIAL := 3 # tier a partir do qual conta como "special" pra hit-confirm/limite.

var attack: AttackComponent

# Estado por combo — reset ao voltar pro neutro (via register_cancel).
var _special_cancels_used: int = 0
# Hit confirm — true se o ataque ATUAL conectou (set por signal do hitbox).
# Reset a cada novo ataque (register_cancel) e ao voltar pro neutro.
var _hit_confirmed: bool = false
# Nome do estado do ataque atual (set em register_cancel); vai no signal
# hit_confirmed quando o golpe conecta.
var _current_attack_name: String = ""
# Resultado de contato do golpe atual: "neutral" fora de golpe, "whiff"
# enquanto nao conectou, "hit"/"block" depois do contato.
var _contact_result: String = "neutral"
# Golpes ja executados na sequencia atual (anti-loop). Reset no neutro.
var _used_moves_in_sequence: Array[String] = []

func _on_initialized() -> void:
	attack = get_component("AttackComponent") as AttackComponent
	# Auto-pluga no hitbox principal pra rastrear hits do fighter.
	# Hits de projétil chamam confirm_hit() direto (ver HadoukenProjectile).
	var hitbox = get_component("HitboxComponent")
	if hitbox and hitbox.has_signal("attack_connected"):
		if not hitbox.attack_connected.is_connected(_on_attack_connected):
			hitbox.attack_connected.connect(_on_attack_connected)

# move_name: projéteis passam o estado que os disparou (o lutador pode já
# ter voltado ao neutro quando o projétil conecta); melee usa o atual.
# Nome do golpe que conectou: explicito (projetil), o da
# sequencia (register_cancel) ou a folha ativa (transicao
# direta nao passa pelo register_cancel).
func _effective_attack_name(move_name: String) -> String:
	if move_name != "":
		return move_name
	if _current_attack_name != "":
		return _current_attack_name
	if fighter and fighter.root_fsm:
		var leaf = fighter.root_fsm.get_active_leaf()
		if leaf:
			return String(leaf.name)
	return ""

func confirm_hit(move_name: String = "") -> void:
	_hit_confirmed = true
	# Contato confirmado; se a resolucao disser que foi defesa,
	# confirm_block() refina o resultado pra "block" sem desfazer o
	# hit-confirm (comportamento historico: contato confirma).
	if _contact_result == "whiff" or _contact_result == "neutral":
		_contact_result = "hit"
	var efetivo := _effective_attack_name(move_name)
	if fighter and fighter.has_method("notify_cooldown_contact"):
		fighter.notify_cooldown_contact(efetivo)
	if fighter and fighter.has_method("notify_conditional_contact"):
		fighter.notify_conditional_contact(efetivo)
	hit_confirmed.emit(efetivo)

# Chamado pela resolucao do strike (HurtboxComponent) no atacante quando o
# contato foi defendido. So refina o resultado; nao mexe no hit-confirm.
func confirm_block() -> void:
	if _contact_result == "hit" or _contact_result == "whiff":
		_contact_result = "block"
	if fighter and fighter.has_method("notify_cooldown_contact"):
		fighter.notify_cooldown_contact(_effective_attack_name(""))
	if fighter and fighter.has_method("notify_conditional_contact"):
		fighter.notify_conditional_contact(_effective_attack_name(""))

func _on_attack_connected(_target_box, _contact_point) -> void:
	confirm_hit()

# ==========================================
# Veredito principal — função PURA (sem efeitos colaterais).
# from = leaf ativo; to = leaf-alvo. Ambos vêm da StateMachine.
# ==========================================
func can_cancel(from: State, to: State) -> bool:
	if from == null or to == null:
		return true

	# 1. Neutro/movimento libera tudo.
	if from.cancel_tier_dim == 0:
		return true

	# 2. Janela: a fase atual do golpe permite cancelar?
	if not _phase_allows_cancel():
		return false

	# 8. Lista do resultado atual: quais categorias de regra valem agora.
	var rules := _rules_for_current_result()

	# 3. Hierarquia de tier (base).
	var ok := "tier" in rules and to.cancel_tier_dim > from.cancel_tier_dim

	# 4. Gatling: cadeia de normais de mesma força (quando habilitado).
	if not ok and "gatling" in rules and enable_gatling and _is_normal(from) and _is_normal(to):
		ok = _gatling_allows(from, to)

	# 5. Self-cancel (rapid fire) — mesmo golpe, se permitido nele.
	var self_cancel := "self" in rules and to.name == from.name and from.can_cancel_self
	if not ok and self_cancel:
		ok = true

	if not ok:
		return false

	# 9. Anti-loop: golpe ja usado na sequencia nao repete, fora do
	# self-cancel permitido acima.
	if block_reused_moves_in_sequence and not self_cancel \
			and String(to.name) in _used_moves_in_sequence:
		return false

	# 6. Hit confirm pra special/super: a lista do resultado precisa liberar
	# "special" E o golpe atual precisa ter conectado (regra historica).
	if require_hit_to_special_cancel and to.cancel_tier_dim >= TIER_SPECIAL \
			and (not ("special" in rules) or not _current_attack_connected()):
		return false

	# 7. Limite de special-cancels por combo.
	if to.cancel_tier_dim >= TIER_SPECIAL and max_special_cancels_per_combo > 0:
		if _special_cancels_used >= max_special_cancels_per_combo:
			return false

	return true

# ==========================================
# Contabiliza a rota do combo. Chamado pela StateMachine DEPOIS de confirmar a
# transição (só quando can_cancel passou e o enter aconteceu de fato).
# ==========================================
func register_cancel(from: State, to: State) -> void:
	if from == null or to == null:
		return
	# Saiu do neutro -> sequencia nova: zera contagens e golpes usados
	# ANTES de registrar o golpe que abre a sequencia.
	if from.cancel_tier_dim == 0:
		_reset_combo()
	# Novo ataque começou → hit ainda não confirmado (vale pra cancels desta nova janela).
	if to.cancel_tier_dim >= 1:
		_hit_confirmed = false
		_current_attack_name = String(to.name)
		_contact_result = "whiff"
		if String(to.name) not in _used_moves_in_sequence:
			_used_moves_in_sequence.append(String(to.name))
	else:
		# Voltou pro neutro -> sequencia acabou.
		_reset_combo()
		return
	if from.cancel_tier_dim >= 1 and to.cancel_tier_dim >= TIER_SPECIAL:
		_special_cancels_used += 1

func _reset_combo() -> void:
	_special_cancels_used = 0
	_hit_confirmed = false
	_contact_result = "neutral"
	_used_moves_in_sequence.clear()

# Reset completo do estado de combo/sequencia (harness entre partidas).
func reset_combo_state() -> void:
	_reset_combo()
	_current_attack_name = ""

# ==========================================
# Helpers de regra
# ==========================================

func _phase_allows_cancel() -> bool:
	if attack == null:
		return true
	match attack.current_phase():
		"startup": return allow_cancel_in_startup
		"active": return allow_cancel_in_active
		"recovery": return allow_cancel_in_recovery
		_: return true # "none" — leaf sem ciclo de ataque (Shoryuken/projétil/movimento)

func _is_normal(s: State) -> bool:
	return s.cancel_tier_dim == 1 or s.cancel_tier_dim == 2

func _gatling_allows(from: State, to: State) -> bool:
	var f := str(from.strength_dim)
	var t := str(to.strength_dim)
	return GATLING.has(f) and t in GATLING[f]

func _current_attack_connected() -> bool:
	# Flag interna setada pelo signal attack_connected do hitbox (auto-plugado
	# no _on_initialized) e resetada a cada novo ataque (em register_cancel).
	return _hit_confirmed

# Leitura publica pra IA confirmar combo sem acessar a flag privada.
func is_hit_confirmed() -> bool:
	return _hit_confirmed

func _rules_for_current_result() -> Array:
	var rules = cancel_lists_by_result.get(_contact_result, [])
	return rules if rules is Array else []

# Leituras publicas do cancel por resultado (testes/ferramentas).
func contact_result() -> String:
	return _contact_result

func used_moves_in_sequence() -> Array[String]:
	return _used_moves_in_sequence.duplicate()
