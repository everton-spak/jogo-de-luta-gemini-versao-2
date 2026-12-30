class_name MoveData
extends Resource

# Dados de um golpe (Fase D). Um arquivo .tres por golpe nesta pasta:
# balancear = editar o .tres, sem tocar em código. O State aplica estes
# valores em _on_initialized() quando move_data está setado na cena.
#
# Frame data real (determinismo etapa 2, 2026-12-21): startup/active/
# recovery sao a duracao do golpe em frames de fisica (60fps), medidos
# golpe a golpe da duracao que a animacao tinha quando ela era o relogio
# (total = ticks da animacao + 1, com a pausa de carga/viagem congelando
# a contagem igual congelava a animacao). A animacao virou so exibicao:
# pausar/forcar o sprite nao muda a duracao do golpe.
# - Corpo-a-corpo: hitbox liga no fim do startup e desliga no fim do
#   active; recovery 0 = hitbox ativa ate o ultimo frame (era assim com
#   a animacao). active+recovery > 0 em todo golpe folha.
# - Variante close (anim_close): active_frames_close/recovery_frames_
#   close valem com o oponente perto; os campos base sao a variante far
#   (ou a unica, sem anim_close).
# - Projetil: spawn_tick e o frame da contagem em que o projetil nasce
#   (medido: frame 5 da animacao a 10fps = tick 31); recovery_frames e
#   o antigo recovery_time em segundos convertido pelos ticks que o
#   timer realmente consumia (0,25s/0,26s = 16f; 0,35s/0,36s = 22f).
# - Excecoes: shoryuken/flash terminam pela fisica (deslize por
#   distancia/parede + subida ate comecar a descer), nao por contagem;
#   active/recovery deles sao o total nominal medido sem parede nem
#   carga (48f leve / 58f pesado), pra painel e validador. Joudan conta
#   53f excluindo o freeze de viagem (pose pausada enquanto avanca ate
#   a distancia/parede); a duracao de parede varia. Os .tres de FSM pai
#   (stand_attack, crouch_attack, air_attack, shoryuken_f_s_m) nao sao
#   golpes folha e ficam zerados.

@export_group("Lifecycle Frames")
@export var startup_frames: int = 3
@export var active_frames: int = 0
@export var recovery_frames: int = 0
@export var active_frames_close: int = 0
@export var recovery_frames_close: int = 0
# Whiff-lag declarativo (ideia do Rivals of Aether, aprovada em
# 2026-12-25): multiplicador da recovery quando o golpe termina
# sem contato (nem hit, nem block). 1.0 = comportamento atual;
# nenhum golpe real usa outro valor ainda (decisao golpe a golpe
# do autor). Recovery efetiva no whiff = round(recovery * mult),
# frames inteiros. Startup/active nao mudam; cancel segue as
# regras atuais. Faixa valida 1.0..2.0 (tools/validate_whiff_lag.gd).
@export var whiff_recovery_multiplier: float = 1.0
# Orcamento de combo no defensor (versao do autor, sem burst,
# 2026-12-26): quanto este golpe enche o medidor do defensor
# ao acertar em hitstun. 0 = comportamento atual; nenhum golpe
# real usa outro valor ainda (decisao golpe a golpe). Block e
# whiff nao acumulam. Parametros do sistema (teto, decaimento,
# fatores) moram no CharacterData do defensor.
@export var combo_budget_cost: int = 0
# Cooldown declarativo por golpe e grupo (ideia do Granblue
# Fantasy Versus: Rising, aprovada em 2026-12-27): frames de
# espera apos o gatilho declarado, durante os quais o golpe
# (e as versoes do mesmo cooldown_group) e recusado no gate,
# sem gastar medidor nem carga. 0 = comportamento atual;
# nenhum golpe real usa outro valor ainda (decisao golpe a
# golpe). cooldown_group vazio = so o proprio golpe bloqueia;
# grupo nomeado = versoes compartilham o bloqueio, com o
# cooldown do golpe usado. cooldown_start: "uso" (ao entrar
# no golpe), "contato" (hit/block/trade; whiff nao dispara)
# ou "fim_projetil" (quando o projetil some: contato, clash,
# chao ou fora da arena; so golpe com projetil). Enquanto o
# gatilho nao chega, o golpe/grupo fica pendente e tambem
# recusado; se o gatilho nunca vem (whiff, interrupcao antes
# do spawn), a pendencia limpa sem cooldown. Faixa valida
# 0..3600 (tools/validate_cooldown.gd).
@export var cooldown_frames: int = 0
@export var cooldown_group: String = ""
@export_enum("uso", "contato", "fim_projetil") var cooldown_start: String = "uso"
# Golpe condicional declarativo de uso limitado (ideia do
# Mortal Kombat 11, Krushing Blow, aprovada em 2026-12-28):
# variante fortalecida que dispara sozinha no contato limpo
# quando o gatilho nomeado e cumprido, consumindo 1 uso por
# partida (persiste entre rounds, zera em partida nova).
# Padrao desligado: gatilho vazio e usos 0 nos 64 golpes;
# nenhum golpe real usa ainda (decisao golpe a golpe).
# Gatilhos: "counter" (acertar o defensor atacando, fora da
# recovery dele), "punish" (acertar o defensor na recovery
# do golpe dele) e "whiffs_seguidos" (acertar depois de 3
# whiffs seguidos do mesmo golpe; contato reseta a
# sequencia). Block, whiff e trade nao disparam nem
# consomem. Efeito: multiplicador de dano (1.0..3.0, apos
# scaling/triangulo/counter/orcamento) e/ou launch (reacao
# vira juggle). Faixa valida em
# tools/validate_conditional.gd.
@export var conditional_trigger: String = ""
@export var conditional_uses_per_match: int = 0
@export var conditional_damage_multiplier: float = 1.0
@export var conditional_launch: bool = false
# Status temporario declarativo empilhavel (ideia do Persona
# 4 Arena Ultimax, ailments, aprovada em 2026-12-29): o golpe
# aplica no defensor um efeito temporario nomeado
# (status_id: "veneno", "trava_movimento" ou
# "dreno_medidor"; parametros do efeito no CharacterData do
# defensor) por status_duration_frames frames. Padrao
# desligado: id vazio e duracao 0 nos 64 golpes; nenhum
# golpe real aplica ainda (decisao golpe a golpe). Aplica so
# no contato limpo e no grab conectado (block e tech nao
# aplicam; trade aplica nos dois). status_clear_on_hit:
# o afetado se livra deste status ao acertar limpo o
# oponente (block/trade nao limpam). Empilhamento, refresh
# e expiracao no Fighter; faixa valida em
# tools/validate_status.gd.
@export var status_id: String = ""
@export var status_duration_frames: int = 0
@export var status_clear_on_hit: bool = true
# Janela de armadura declarativa por golpe (ideia do Tekken
# 8, Power Crush, aprovada em 2026-12-30): dentro da
# janela de frames do golpe [armor_start_frame,
# armor_end_frame], o golpe absorve ate armor_max_hits
# hits dos tipos declarados em armor_vs (lista separada
# por virgula com high/mid/low; vazio = high,mid, o
# padrao do Power Crush: baixo e throw vencem). Absorver
# toma o dano (x armor_damage_multiplier) sem hitstun
# nem interrupcao: a transicao do golpe continua.
# armor_absorb_delay_frames congela o relogio do golpe
# absorvente por esses frames apos absorver (0 = sem
# atraso alem do hitstop normal). KO ainda vence (dano
# letal nao e absorvido); block nao consome armadura;
# trade absorve dos dois lados; projetil conta pelo
# attack_level dele. Padrao desligado: janela 0..0 e
# max_hits 0 nos 64 golpes; nenhum golpe real usa ainda
# (decisao golpe a golpe). Faixa valida em
# tools/validate_armor.gd.
@export var armor_start_frame: int = 0
@export var armor_end_frame: int = 0
@export var armor_max_hits: int = 0
@export var armor_damage_multiplier: float = 1.0
@export var armor_vs: String = ""
@export var armor_absorb_delay_frames: int = 0

@export_group("Animação")
@export var animation_name: String = ""
@export var recovery_state: String = ""
@export var charge_pause_frame: int = -1
# Frame do relogio do golpe em que a pausa de carga engaja (medido do
# charge_pause_frame da animacao; a contagem manda, o sprite so pausa).
@export var charge_pause_tick: int = 0
@export var anim_close: String = ""
@export var offset_close: Vector2 = Vector2.ZERO
@export var size_close: Vector2 = Vector2.ZERO
@export var anim_far: String = ""
@export var offset_far: Vector2 = Vector2.ZERO
@export var size_far: Vector2 = Vector2.ZERO

@export_group("Hitbox")
@export var hitbox_offset: Vector2 = Vector2(78, -104)
@export var hitbox_size: Vector2 = Vector2(65, 52)
@export var damage: int = 5
@export var hitstun: float = 0.2
@export var knockback: Vector2 = Vector2(195, -65)
@export_enum("high", "mid", "low") var attack_level: String = "mid"
@export var can_cancel_self: bool = false

@export_group("Projétil (só ProjectileAttackState)")
@export var spawn_marker_name: String = "ProjectileSpawn"
@export var spawn_marker_alt: String = ""
@export var proj_speed: float = 400.0
@export var proj_speed_y: float = 0.0
@export var proj_damage: int = 8
@export var proj_hitstun: float = 0.30
@export var proj_knockback: Vector2 = Vector2(260, -65)
# Frame da contagem do golpe em que o projetil nasce (0 = sem projetil).
@export var spawn_tick: int = 0
