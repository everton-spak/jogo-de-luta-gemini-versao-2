class_name ProjectileAttackState
extends State

# Base para ataques que disparam projétil (Hadouken stand/crouch/air).
# Determinismo etapa 2: spawn e fim pela contagem de frames do .tres
# (spawn_tick e startup+active+recovery), nao pela animacao. O relogio
# (_clock) avanca todo tick em que a animacao avancaria: inclusive nos
# ticks de carga antes do charge_pause_frame, e congela com a pausa de
# carga engajada — reproduz tick a tick o timing antigo (spawn no
# frame 5 da animacao = tick 31; recovery_time em segundos virou
# recovery_frames: 0,25s/0,26s = 16f, 0,35s/0,36s = 22f).
# Charge phase + macro-cancel vêm dos helpers de State.gd (_tick_charge, _check_macro).

@export_group("Projétil")
@export var projectile_scene: PackedScene
# Frame da contagem em que o projetil nasce (vem do .tres).
@export var spawn_tick: int = 0
@export var spawn_marker_name: String = "ProjectileSpawn"
# Marker alternativo (ex: "ProjectileSpawnAir") tentado antes do principal — útil para Air
@export var spawn_marker_alt: String = ""
@export var spawn_offset_fallback: Vector2 = Vector2(65.0, -104.0)

@export var proj_speed: float = 400.0
@export var proj_speed_y: float = 0.0
@export var proj_damage: int = 8
@export var proj_hitstun: float = 0.30
@export var proj_knockback: Vector2 = Vector2(260, -65)

var _spawned: bool = false
# True na fase de recovery pos-animacao (lido pela IA pra punish).
var _in_recovery: bool = false
var _clock: int = 0
# Whiff-lag declarativo: recovery efetiva sem contato, resolvida
# no enter. Contato do projétil (hit/block) confirma no
# CancelComponent do dono; se chegar durante a recovery
# alongada, a efetiva volta pra normal. 1.0 = neutro.
var _whiff_recovery_frames: int = 0
# Hitstop expirou com a pausa de carga engajada: o play() despausava
# a animacao de vez, entao o relogio segue avancando durante a carga
# ate o release (ver State.hitstop_resumed).
var _hitstop_clock_override: bool = false

func enter(_payload: Dictionary = {}) -> void:
	super.enter(_payload)
	_spawned = false
	_in_recovery = false
	_clock = 0
	_whiff_recovery_frames = AttackComponent.whiff_recovery_for(
		recovery_frames, whiff_recovery_multiplier)
	_hitstop_clock_override = false
	_reset_charge()
	# Stand/crouch zeram momentum; air mantém
	if fighter and stance_dim != "air":
		fighter.velocity = Vector2.ZERO
	if anim and animation_name != "":
		anim.play(animation_name)

func charge_clock_frames() -> int:
	return _clock

# Fim do hitstop: sprite avanca 1 tick com a FSM congelada; relogio
# avanca junto. Spawn/fim so sao checados no proximo physics_update,
# igual a leitura do frame da animacao fazia. Se a pausa de carga
# estava engajada, o play() despausava a animacao de vez (override).
# Se a animacao ja tinha acabado e a recovery ainda nao tinha comecado
# quando o hitstop congelou a FSM, o play() reiniciava a animacao e a
# recovery so comecava depois dela tocar de novo — relogio reinicia.
func hitstop_resumed() -> void:
	if not _in_recovery and _clock >= startup_frames + active_frames - 1:
		_clock = 1
	else:
		_clock += 1
	if special and special.charge_anim_paused():
		_hitstop_clock_override = true

func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var charging_btn := _get_charging_button()

	# Macro-cancel: hybrid_dash (light) ou super_throw (heavy).
	if _check_macro(charging_btn):
		return

	# Charge phase: pausa anim enquanto botão segurado. O relogio so
	# congela quando a pausa engaja (animacao no charge_pause_frame);
	# antes disso ele avanca igual a animacao avancava.
	if _tick_charge(charging_btn):
		if _hitstop_clock_override or not (special and special.charge_anim_paused()):
			_clock += 1
		return

	_hitstop_clock_override = false
	_clock += 1

	if not _spawned and spawn_tick > 0 and _clock >= spawn_tick:
		_spawned = true
		_spawn_projectile()

	if recovery_frames > 0 and _clock >= startup_frames + active_frames:
		_in_recovery = true

	if _clock >= startup_frames + active_frames \
			+ effective_recovery_frames():
		transition_requested.emit(_resolve_recovery_state(), {})

# Recovery que vale agora (whiff-lag): normal com contato
# confirmado (hit/block), alongada enquanto for whiff.
func effective_recovery_frames() -> int:
	if whiff_recovery_multiplier <= 1.0:
		return recovery_frames
	var cancel = fighter.get_component("CancelComponent") \
		if fighter else null
	if cancel and cancel.has_method("contact_result") \
			and String(cancel.contact_result()) in ["hit", "block"]:
		return recovery_frames
	return _whiff_recovery_frames

func _resolve_recovery_state() -> String:
	if recovery_state != "":
		return recovery_state
	# Air → FallState; outros → IdleState
	return "FallState" if stance_dim == "air" else "IdleState"

func _spawn_projectile() -> void:
	# Delegado pro ProjectileSpawnerComponent (busca por nome — não usa cast de
	# classe pra funcionar mesmo se o class_name ainda não foi indexado pelo editor).
	# call() invoca o método duck-typed, contornando o tipo estático Component.
	if not fighter:
		push_warning("[ProjectileAttackState] fighter null — projétil não disparado")
		return
	var spawner = fighter.get_component("ProjectileSpawnerComponent")
	if spawner == null:
		push_warning("[ProjectileAttackState] ProjectileSpawnerComponent não encontrado na cena — projétil não disparado")
		return
	var scaled_damage: int = int(proj_damage * _charge_multiplier)
	spawner.call("spawn_and_launch",
		projectile_scene,
		spawn_marker_name,
		spawn_marker_alt,
		spawn_offset_fallback,
		proj_speed, proj_speed_y,
		scaled_damage, proj_hitstun, proj_knockback,
		_charge_multiplier, String(name), combo_budget_cost,
		{
			"trigger": conditional_trigger,
			"uses": conditional_uses_per_match,
			"multiplier": conditional_damage_multiplier,
			"launch": conditional_launch,
		},
		{
			"id": status_id,
			"duration": status_duration_frames,
			"clear_on_hit": status_clear_on_hit,
		}
	)
