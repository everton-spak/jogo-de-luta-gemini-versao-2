class_name CharacterData
extends Resource

# Dados de um personagem (Fase F, blueprint do FightingChampion).
# Um .tres por personagem nesta pasta. A mistura de arquetipos
# (Zoner/Grappler/Rushdown) soma 1.0 e alimenta o triangulo de vantagem
# aplicado no dano (HurtboxComponent): Zoner > Rushdown > Grappler > Zoner.
# Espelho (mesma mistura dos dois lados) = multiplicador 1.0, sem mudanca.

@export var character_id: String = "balanced"
@export var display_name: String = "Equilibrado"

@export_group("Mistura de arquetipos (soma 1.0)")
@export_range(0.0, 1.0) var zoner_mix: float = 0.34
@export_range(0.0, 1.0) var grappler_mix: float = 0.33
@export_range(0.0, 1.0) var rushdown_mix: float = 0.33

@export_group("Identidade")
# Vida maxima do personagem, aplicada no HealthComponent em
# Fighter.apply_character. Zoner usa 950 (pacote 4 de balanceamento,
# 2026-12-16, ajuste fino 900 -> 950 em 2026-12-18: paga pelo controle
# de espaco com menos vida); os demais
# ficam no padrao 1000.
@export var max_health: int = 1000
# 1.0 = sem counter-hit especial. Zoner usa 1.25 (blueprint era 1.5;
# pacote 3 de balanceamento, 2026-12-16).
@export var counter_hit_multiplier: float = 1.0
# Cor aplicada sobre o sprite (multiplica a cor base da cena).
@export var tint: Color = Color.WHITE
# Nome do estado -> caminho do .tres que substitui o move_data original
# quando este personagem e aplicado (Fighter.apply_character).
@export var move_data_overrides: Dictionary = {}


@export_group("Stances de combate (dimensao declarada)")
# Stance de COMBATE (ideia do Black Trigram, aprovada em
# 2026-12-23): nao confundir com stance_dim da FSM, que e a
# postura fisica (ground/air/crouch). Aqui o personagem declara
# as stances que tem, o pool de golpes (nomes dos estados folha
# de ataque) permitido em cada uma, os golpes universais (valem
# em qualquer stance) e os estados neutros em que a troca e
# permitida. Balanced/Zoner declaram uma stance unica "base"
# com todos os golpes atuais: comportamento identico ao de
# antes. Lutador futuro de postura declara duas ou mais e
# nasce sem codigo novo; a troca em si (input) e decisao dele.
@export var initial_stance: String = "base"
@export var stances: Dictionary = {"base": {"name": "Base", "moves": ["StandLightPunch", "StandLightKick", "StandHeavyPunch", "StandHeavyKick", "StandHadoukenLight", "StandHadoukenHeavy", "StandTatsumakiLight", "StandTatsumakiHeavy", "StandJoudanLight", "StandJoudanHeavy", "CrouchLightPunch", "CrouchLightKick", "CrouchHeavyPunch", "CrouchHeavyKick", "CrouchHadoukenLight", "CrouchHadoukenHeavy", "CrouchTatsumakiLight", "CrouchTatsumakiHeavy", "AirLightPunch", "AirLightKick", "AirHeavyPunch", "AirHeavyKick", "AirHadoukenLight", "AirHadoukenHeavy", "AirTatsumakiLight", "AirTatsumakiHeavy", "AirDivekickLight", "AirDivekickHeavy", "ShoryukenLight", "ShoryukenHeavy", "NormalThrowState", "SuperThrowState", "HybridDashState"]}}
@export var stance_universal_moves: Array = []
@export var stance_switch_states: Array = ["IdleState", "WalkState", "RunState", "CrouchState"]
@export_group("Condicoes nomeadas com escopo")
# Registro de condicoes (ideia do Fray, aprovada em
# 2026-12-24): conditions e o escopo GLOBAL do lutador
# (nome -> {source, parametros}); stance_condition_overrides
# e a sobrescrita LOCAL por stance (stance -> nome -> definicao
# com "override": true, senao o validador acusa sombreamento
# nao declarado); condition_usage separa pre-requisito (so
# permite, gate le) de avanco (dispara sozinho no tick).
# Fontes validas e padroes em ConditionRegistry. Balanced/
# Zoner declaram o padrao sem sobrescrita: mesmo comportamento.
@export var conditions: Dictionary = {"no_chao": {"source": "on_floor"}, "em_neutro": {"source": "neutral_tag"}, "pode_trocar_stance": {"source": "stance_switch_state"}, "golpe_no_pool": {"source": "move_in_pool"}, "medidor_cheio": {"source": "meter_at_least", "amount": 100.0}, "carga_pronta": {"source": "dir_charge_ready", "dir": "B", "msec": 600.0}, "tem_veneno": {"source": "has_status", "status": "veneno"}, "tem_trava_movimento": {"source": "has_status", "status": "trava_movimento"}, "tem_dreno_medidor": {"source": "has_status", "status": "dreno_medidor"}}
@export var stance_condition_overrides: Dictionary = {}
@export var condition_usage: Dictionary = {"prerequisite": ["em_neutro", "pode_trocar_stance", "golpe_no_pool", "medidor_cheio", "carga_pronta", "tem_veneno", "tem_trava_movimento", "tem_dreno_medidor"], "advance": ["no_chao"]}
@export_group("Orcamento de combo no defensor")
# Versao do autor do orcamento anti-reset (inspirado no
# Undizzy/Drama do Skullgirls, SEM botao de burst, decisao de
# 2026-12-26): o medidor do defensor enche com o
# combo_budget_cost de cada golpe que acerta em hitstun e so
# comeca a esvaziar apos combo_budget_neutral_frames frames
# livre em neutro, decaindo combo_budget_decay_per_frame por
# frame. Se um hit chegar com o medidor no teto ou acima
# (reset antes de esvaziar), o dano e multiplicado por
# combo_budget_damage_factor e o pushback por
# combo_budget_pushback_factor; no canto, o afastamento extra
# que nao cabe transfere pro atacante recuar. Fatores 1.0 =
# comportamento atual; valores reais sao decisao do autor.
@export var combo_budget_cap: int = 100
@export var combo_budget_neutral_frames: int = 30
@export var combo_budget_decay_per_frame: int = 2
@export var combo_budget_damage_factor: float = 1.0
@export var combo_budget_pushback_factor: float = 1.0

@export_group("Status temporario empilhavel")
# Ailments do Persona 4 Arena Ultimax adaptados
# (2026-12-29): regra de empilhamento e parametros dos
# efeitos nomeados que um golpe pode aplicar neste
# personagem (status_id/status_duration_frames/
# status_clear_on_hit no .tres do golpe, padrao desligado
# nos 64). Ate status_max_simultaneous status diferentes
# ao mesmo tempo; reaplicar o mesmo renova pela MAIOR
# duracao entre restante e nova; aplicar um novo acima do
# maximo empurra o mais antigo pra fora. Efeitos:
# - veneno: tick_damage a cada tick_interval_frames,
#   sem matar (para em 1 HP);
# - trava_movimento: speed_multiplier na caminhada/corrida;
# - dreno_medidor: amount de medidor a cada
#   tick_interval_frames, transferido pro oponente.
# Valores abaixo sao os parametros declarados padrao; so
# agem se algum golpe aplicar o status (nenhum aplica
# ainda, decisao golpe a golpe do autor).
@export var status_max_simultaneous: int = 3
@export var status_effects: Dictionary = {"veneno": {"tick_interval_frames": 60, "tick_damage": 5}, "trava_movimento": {"speed_multiplier": 0.5}, "dreno_medidor": {"tick_interval_frames": 60, "amount": 5.0}}

@export_group("Hurtbox por postura")
# Geometria da hurtbox do personagem (fase 5 das caixas do Ryu,
# 2026-12-23): Balanced acompanha o SHINRYU 2.0, Zoner mantem a
# referencia anterior. ZERO = usa os valores da cena
# (PostureComponent), pra lutador novo nao quebrar sem preencher.
# Corpo/pushbox nao muda: so a caixa de receber golpe.
@export var hurt_stand_size: Vector2 = Vector2.ZERO
@export var hurt_stand_pos: Vector2 = Vector2.ZERO
@export var hurt_crouch_size: Vector2 = Vector2.ZERO
@export var hurt_crouch_pos: Vector2 = Vector2.ZERO
@export var hurt_air_size: Vector2 = Vector2.ZERO
@export var hurt_air_pos: Vector2 = Vector2.ZERO

@export_group("Alinhamento visual do sprite")
# Offset Y de DISPLAY do sprite em PIXELS DO JOGO, por
# (PostureComponent divide pela escala ao aplicar em
# AnimatedSprite2D.offset, que e multiplicado pela escala.)
# postura, pra prender os pes no chao sem mexer em hitbox, hurtbox,
# corpo/pushbox, fisica ou hash de gameplay (sprite e cosmetico no
# StateHash/snapshot). Medido em 2026-12-23: o sprite vazava abaixo
# do chao (y=130) em pe/agachado e nos ataques no chao.
@export var sprite_y_stand: float = 0.0
@export var sprite_y_crouch: float = 0.0
@export var sprite_y_air: float = 0.0
# Extra por animacao, chave "postura:animacao" (ex.: animacao em pe
# tocada agachado, como tatsumaki/hadouken agachados, herda o
# deslocamento visual da postura e precisa de compensacao propria).
@export var sprite_anim_y_offsets: Dictionary = {}

@export_group("Personalidade de CPU")
# Estilo da IA quando controla este personagem (ideia do 3D Fighter,
# aprovada em 2026-12-17). Personalidade = estilo; nivel de
# dificuldade (F7) = competencia. Lutador novo do blueprint entra
# so preenchendo estes dados, sem codigo novo na IA.
# Distancia (px) que a CPU tenta manter: curta = pressionador,
# longa = zoner que recua pra carregar.
@export_range(80.0, 900.0) var ai_preferred_distance: float = 260.0
# Quanto busca atacar/pressionar e avancar (0..1).
@export_range(0.0, 1.0) var ai_aggression: float = 0.6
# Tendencia a throw contra quem bloqueia (0..1).
@export_range(0.0, 1.0) var ai_throw_tendency: float = 0.5
# Tendencia a punir recovery do oponente (0..1).
@export_range(0.0, 1.0) var ai_punish_tendency: float = 0.6
# Tendencia a recuar/manter distancia quando o oponente encosta (0..1).
@export_range(0.0, 1.0) var ai_retreat_tendency: float = 0.4

# Quanto o triangulo pesa no dano: vantagem liquida maxima teorica e 1.0
# (arquetipo puro contra o arquetipo que ele vence), entao o teto e +35%
# (era 0.5/+50%; pacote 3 de balanceamento, 2026-12-16).
const TRIANGLE_WEIGHT: float = 0.35

func mix_sum() -> float:
	return zoner_mix + grappler_mix + rushdown_mix

# Vantagem bruta deste personagem sobre o oponente (0..1), pelo triangulo
# Zoner > Rushdown > Grappler > Zoner, ponderada pelas misturas.
func advantage_over(other: CharacterData) -> float:
	if other == null:
		return 0.0
	return zoner_mix * other.rushdown_mix \
		+ rushdown_mix * other.grappler_mix \
		+ grappler_mix * other.zoner_mix

# Multiplicador de dano deste personagem atacando o oponente.
# Liquido: vantagem minha menos vantagem dele. Espelho = 1.0 exato.
func damage_multiplier_vs(other: CharacterData) -> float:
	if other == null:
		return 1.0
	var net := advantage_over(other) - other.advantage_over(self)
	return 1.0 + TRIANGLE_WEIGHT * net

# --- Stances de combate (consulta pura dos dados declarados) ---

func stance_ids() -> Array:
	var ids: Array = []
	for id in stances.keys():
		ids.append(String(id))
	ids.sort()
	return ids

func has_stance(stance_id: String) -> bool:
	return stances.has(stance_id)

func stance_display_name(stance_id: String) -> String:
	var def = stances.get(stance_id, {})
	if typeof(def) == TYPE_DICTIONARY:
		return String(def.get("name", stance_id))
	return stance_id

func stance_moves(stance_id: String) -> Array:
	var def = stances.get(stance_id, {})
	if typeof(def) == TYPE_DICTIONARY \
			and typeof(def.get("moves", [])) == TYPE_ARRAY:
		return def["moves"]
	return []

# Golpe permitido na stance: pool dela ou universal declarado.
func move_allowed_in_stance(move_name: String, stance_id: String) -> bool:
	if move_name in stance_universal_moves:
		return true
	return move_name in stance_moves(stance_id)

# Todos os golpes declarados em alguma stance ou como universais.
func all_declared_moves() -> Array:
	var out: Array = []
	for stance_id in stance_ids():
		for move_name in stance_moves(stance_id):
			if not String(move_name) in out:
				out.append(String(move_name))
	for move_name in stance_universal_moves:
		if not String(move_name) in out:
			out.append(String(move_name))
	return out
