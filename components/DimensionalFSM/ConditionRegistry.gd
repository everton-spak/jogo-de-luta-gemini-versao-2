class_name ConditionRegistry
extends RefCounted

# Registro de condicoes nomeadas com escopo (ideia do Fray,
# aprovada em 2026-12-24). Em vez de cada estado/golpe ler a
# condicao na mao (is_on_floor, pool da stance, carga, medidor),
# o personagem declara as condicoes em dados (CharacterData:
# conditions = escopo global do lutador;
# stance_condition_overrides = sobrescrita local por stance,
# so vale com "override": true declarado) e o codigo pergunta
# pelo nome: fighter.check_condition("no_chao").
#
# Pre-requisito x avanco (separacao do Fray): condition_usage
# declara o papel de cada condicao. Pre-requisito so PERMITE
# (gate le e decide); avanco DISPARA sozinho quando vira
# verdadeiro (o estado consulta fighter.condition_advance_ready
# no tick e transiciona). Condicao so pre-requisito nunca
# dispara avanco, mesmo verdadeira.
#
# Condicoes sao leitura derivada de estado ja snapshotado
# (chao, folha ativa, stance, medidor, carga): nao guardam
# estado proprio, entao nao entram em snapshot/hash/rollback.
# Balanced/Zoner declaram as condicoes padrao sem sobrescrita
# local: comportamento identico ao de antes do registro.

# Fontes de leitura validas (validador acusa fonte fora daqui).
const SOURCES: Array = [
	"on_floor", "neutral_tag", "stance_switch_state",
	"move_in_pool", "meter_at_least", "dir_charge_ready",
	"has_status", "not", "global",
]

# Declaracao padrao (escopo global), usada quando o personagem
# nao declara conditions ou ainda nao foi aplicado.
const DEFAULT_CONDITIONS: Dictionary = {
	"no_chao": {"source": "on_floor"},
	"em_neutro": {"source": "neutral_tag"},
	"pode_trocar_stance": {"source": "stance_switch_state"},
	"golpe_no_pool": {"source": "move_in_pool"},
	"medidor_cheio": {"source": "meter_at_least", "amount": 100.0},
	"carga_pronta": {"source": "dir_charge_ready",
		"dir": "B", "msec": 600.0},
	"tem_veneno": {"source": "has_status",
		"status": "veneno"},
	"tem_trava_movimento": {"source": "has_status",
		"status": "trava_movimento"},
	"tem_dreno_medidor": {"source": "has_status",
		"status": "dreno_medidor"},
}

# Papel padrao: no_chao e o avanco real existente (aterrissagem
# do FallState); o resto e pre-requisito (gate nao dispara so).
const DEFAULT_USAGE: Dictionary = {
	"prerequisite": ["em_neutro", "pode_trocar_stance",
		"golpe_no_pool", "medidor_cheio", "carga_pronta",
		"tem_veneno", "tem_trava_movimento",
		"tem_dreno_medidor"],
	"advance": ["no_chao"],
}

static func declared_conditions(data) -> Dictionary:
	if data != null and typeof(data.conditions) == TYPE_DICTIONARY \
			and not data.conditions.is_empty():
		return data.conditions
	return DEFAULT_CONDITIONS

static func declared_usage(data) -> Dictionary:
	if data != null \
			and typeof(data.condition_usage) == TYPE_DICTIONARY \
			and not data.condition_usage.is_empty():
		return data.condition_usage
	return DEFAULT_USAGE

static func is_advance(data, cond_name: String) -> bool:
	var usage := declared_usage(data)
	var advance = usage.get("advance", [])
	return typeof(advance) == TYPE_ARRAY and cond_name in advance

static func is_prerequisite(data, cond_name: String) -> bool:
	var usage := declared_usage(data)
	var pre = usage.get("prerequisite", [])
	return typeof(pre) == TYPE_ARRAY and cond_name in pre

# Definicao efetiva: sobrescrita local da stance atual so
# sombreia o global se declarada com "override": true.
# Sombreamento sem declaracao e ignorado aqui e erro no
# validador (tools/validate_conditions.gd).
static func resolve_definition(data, stance_id: String,
		cond_name: String) -> Dictionary:
	if data != null \
			and typeof(data.stance_condition_overrides) \
				== TYPE_DICTIONARY:
		var por_stance = data.stance_condition_overrides.get(
			stance_id, {})
		if typeof(por_stance) == TYPE_DICTIONARY \
				and por_stance.has(cond_name):
			var local = por_stance[cond_name]
			if typeof(local) == TYPE_DICTIONARY \
					and bool(local.get("override", false)):
				return local
	var global_defs := declared_conditions(data)
	var def = global_defs.get(cond_name, {})
	return def if typeof(def) == TYPE_DICTIONARY else {}

static func evaluate(fighter, cond_name: String,
		context: Dictionary = {}) -> bool:
	if fighter == null:
		return false
	var data = fighter.character_data
	var def := resolve_definition(
		data, String(fighter.current_stance_id), cond_name)
	if def.is_empty():
		return false
	return _evaluate_def(fighter, def, context, 0)

static func _evaluate_def(fighter, def: Dictionary,
		context: Dictionary, depth: int) -> bool:
	if depth > 8:
		return false
	var data = fighter.character_data
	match String(def.get("source", "")):
		"on_floor":
			return fighter.is_on_floor()
		"neutral_tag":
			return fighter.root_fsm != null \
				and "Neutral" in fighter.root_fsm.get_tags()
		"stance_switch_state":
			if data == null or fighter.root_fsm == null:
				return false
			var leaf = fighter.root_fsm.get_active_leaf()
			if leaf == null:
				return false
			return String(leaf.name) \
					in data.stance_switch_states \
				and int(leaf.cancel_tier_dim) == 0
		"move_in_pool":
			if data == null:
				return true
			return data.move_allowed_in_stance(
				String(context.get("move", "")),
				String(fighter.current_stance_id))
		"meter_at_least":
			var meter = fighter.get_component("MeterBar")
			if meter == null:
				return false
			var amount := float(context.get("amount",
				def.get("amount", 0.0)))
			return float(meter.current_value) >= amount
		"dir_charge_ready":
			var charge = fighter.get_component(
				"ChargeTrackerComponent")
			if charge == null:
				return false
			var dir := String(context.get("dir",
				def.get("dir", "B")))
			var msec := float(context.get("msec",
				def.get("msec", 600.0)))
			return charge.is_dir_charge_ready(dir, msec)
		"has_status":
			# Status temporario ativo neste lutador
			# (ailments; leitura do estado snapshotado).
			var status_id := String(context.get("status",
				def.get("status", "")))
			return fighter.has_method("has_status") \
				and fighter.has_status(status_id)
		"not":
			# Inversao de outra condicao nomeada (escopo atual).
			return not evaluate(fighter,
				String(def.get("condition", "")), context)
		"global":
			# Referencia explicita ao escopo global, ignorando
			# a sobrescrita local da stance atual.
			var global_defs := declared_conditions(data)
			var alvo = global_defs.get(
				String(def.get("condition", "")), {})
			if typeof(alvo) != TYPE_DICTIONARY or alvo.is_empty():
				return false
			return _evaluate_def(fighter, alvo, context, depth + 1)
	return false
