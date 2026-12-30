class_name StateHash
extends RefCounted

# Hash de estado da luta (determinismo etapa 0, ideia do DARKLINGS
# aprovada pelo Everton em 2026-12-21): resumo serializavel do que
# define a luta num frame, com hash estavel, pra provar replay:
# mesmos inputs re-simulados tem que gerar o mesmo hash frame a
# frame. So observa; nao muda comportamento nenhum.
#
# Entra: fase/round/vitorias/timer, e por lutador personagem,
# posicao, velocidade, HP, barras (meter/guard/stun), facing,
# estado ativo da FSM + frames nele, stance de combate, tags,
# flags de air dash/wall
# cling, orcamento de combo do defensor (medidor, contador
# de neutro, recuo do canto) e projeteis vivos (dono,
# posicao, velocidade, golpe).
# Fora: cosmetico (camera, VFX, HUD, sprite) e relogio absoluto.
# Floats quantizados em centesimos de pixel. Desde a etapa 4 a
# posicao/velocidade sao ponto fixo exato (espelho fecha frame a
# frame, ver test_fisica_fixa); a quantizacao fica pelas barras e
# pelo timer, que seguem float, e ainda pega qualquer divergencia
# real de simulacao.

const ARENA_CENTER_X := 960.0

static func _q(valor: float) -> String:
	return "%.2f" % snappedf(valor, 0.01)

static func _bar(fighter: Fighter, nome: String) -> float:
	var bar = fighter.get_component(nome) if fighter else null
	return float(bar.current_value) if bar else 0.0

static func _fighter_part(fighter: Fighter, mirror: bool) -> String:
	if not fighter:
		return "ausente"
	var pos := fighter.global_position
	var vel := fighter.velocity
	if mirror:
		pos.x = ARENA_CENTER_X * 2.0 - pos.x
		vel.x = -vel.x
	var hp = fighter.get_component("HealthComponent")
	var facing_comp = fighter.get_component("FacingComponent")
	var facing := float(facing_comp.current_facing) if facing_comp else 0.0
	if mirror:
		facing = -facing
	var fsm = fighter.get("root_fsm")
	var leaf = fsm.get_active_leaf() if fsm and fsm.has_method("get_active_leaf") else null
	var tags: Array = fsm.get_tags() if fsm else []
	tags.sort()
	# Whiff-lag: resultado de contato e recovery efetiva do
	# golpe rodando distinguem whiff alongado de recovery normal.
	var cancel_comp = fighter.get_component("CancelComponent")
	var contato := String(cancel_comp.contact_result()) \
		if cancel_comp and cancel_comp.has_method("contact_result") \
		else "?"
	var atk_comp = fighter.get_component("AttackComponent")
	var recovery_efetiva := str(int(atk_comp.effective_recovery_frames())) \
		if atk_comp and atk_comp.has_method("effective_recovery_frames") \
		and atk_comp.current_move_state() != null else "-"
	return "|".join([
		fighter.character_id,
		fighter.current_stance_id,
		_q(pos.x), _q(pos.y), _q(vel.x), _q(vel.y),
		str(int(hp.current_health)) if hp else "?",
		_q(_bar(fighter, "MeterBar")),
		_q(_bar(fighter, "GuardBar")),
		_q(_bar(fighter, "StunBar")),
		_q(facing),
		String(leaf.name) if leaf else "?",
		str(int(leaf.state_frames)) if leaf else "?",
		",".join(tags),
		"1" if fighter.air_dash_used else "0",
		"1" if fighter.wall_cling_used else "0",
		"1" if fighter.is_on_floor() else "0",
		contato,
		recovery_efetiva,
		str(int(fighter.combo_budget_meter)),
		str(int(fighter.combo_budget_neutral_count)),
		str(int(fighter.combo_budget_recoil_frames_left)),
		fighter.cooldown_hash_part(),
		fighter.conditional_hash_part(),
		fighter.status_hash_part(),
		fighter.armor_hash_part(),
	])

static func _projectiles_part(mm: MatchManager, mirror: bool) -> String:
	var partes: Array[String] = []
	var root := mm.get_parent() if mm else null
	if root:
		for child in root.get_children():
			if child is HadoukenProjectile and child.is_active():
				var dono := "p1" if child.owner_fighter() == mm.fighter_p1 else "p2"
				if mirror:
					dono = "p2" if dono == "p1" else "p1"
				var pos: Vector2 = child.global_position
				var vel_x: float = child.velocity_x()
				if mirror:
					pos.x = ARENA_CENTER_X * 2.0 - pos.x
					vel_x = -vel_x
				partes.append("%s:%s,%s,%s,%s" % [dono, _q(pos.x),
					_q(pos.y), _q(vel_x), child.source_move_name])
	partes.sort()
	return ";".join(partes)

# mirror=true produz o resumo como se os lados estivessem trocados
# (lutadores invertidos e x espelhado no centro da arena), pra
# comparar uma partida com a mesma partida de lados trocados.
static func snapshot_string(mm: MatchManager, mirror: bool = false) -> String:
	if not mm:
		return "sem-match-manager"
	var primeiro: Fighter = mm.fighter_p2 if mirror else mm.fighter_p1
	var segundo: Fighter = mm.fighter_p1 if mirror else mm.fighter_p2
	var vitorias := "%d-%d" % [mm.p2_wins, mm.p1_wins] if mirror \
		else "%d-%d" % [mm.p1_wins, mm.p2_wins]
	return "\n".join([
		"fase=%d round=%d vitorias=%s timer=%s" % [int(mm.phase),
			mm.current_round, vitorias, _q(mm._timer_accum)],
		"p1=" + _fighter_part(primeiro, mirror),
		"p2=" + _fighter_part(segundo, mirror),
		"projeteis=" + _projectiles_part(mm, mirror),
	])

static func snapshot_hash(mm: MatchManager, mirror: bool = false) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(snapshot_string(mm, mirror).to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)

# Comparacao com tolerancia entre dois snapshots (diagnostico de
# divergencia): tokens nao numericos precisam ser
# identicos; numericos, dentro de eps. Retorna a maior diferenca
# numerica, ou -1.0 se a estrutura diferir.
static func max_numeric_diff(a: String, b: String) -> float:
	var ta := _tokens(a)
	var tb := _tokens(b)
	if ta.size() != tb.size():
		return -1.0
	var maior := 0.0
	for i in ta.size():
		if ta[i].is_valid_float() and tb[i].is_valid_float():
			maior = maxf(maior, absf(float(ta[i]) - float(tb[i])))
		elif ta[i] != tb[i]:
			return -1.0
	return maior

static func _tokens(texto: String) -> Array:
	var limpo := texto
	for sep in ["\n", "|", "=", ",", ";", ":"]:
		limpo = limpo.replace(sep, " ")
	return limpo.split(" ", false)
