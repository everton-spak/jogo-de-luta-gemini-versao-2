class_name StandJoudanLight
extends AttackStateBase

@export var velocity: float = 500.0
@export var distance: float = 150.0
# Frame do relogio do golpe onde a pose congela (freeze) enquanto o
# personagem ainda avanca. Medido do antigo frame 4 da animacao
# (14fps): freeze engaja com o relogio em 18. Nao afeta a distancia:
# apos atingir `distance`, a anim retoma e toca o resto.
@export var travel_pause_clock: int = 18

var _start_x: float = 0.0
var _stopped: bool = false
var _anim_paused: bool = false

func _ready() -> void:
	stance_dim = "ground"
	type_dim = "joudan"
	strength_dim = "light"
	cancel_tier_dim = 3

func _apply_enter_velocity() -> void:
	_stopped = false
	_anim_paused = false
	if movement: movement.stop_horizontal()
	if fighter: _start_x = fighter.global_position.x

func _on_launch() -> void:
	if attack: attack.enable_hitbox()
	if movement: movement.apply_facing_impulse(velocity)

func _during_active(_delta: float) -> void:
	if _stopped or not fighter: return

	# Pausa a anim no travel_pause_clock (freeze pose), mas o personagem segue avançando.
	if not _anim_paused and anim != null and attack != null and attack.clock_elapsed() >= travel_pause_clock:
		anim.pause()
		_anim_paused = true

	# Critério ÚNICO de parada do movimento: distância ou parede.
	var traveled: float = abs(fighter.global_position.x - _start_x)
	if traveled >= distance or fighter.is_on_wall():
		_stopped = true
		if movement: movement.stop_horizontal()
		# Retoma anim pra tocar o resto dos frames.
		if anim != null: anim.resume()
		return

	# Re-aplica velocity todo frame (override do friction do StandAttack).
	if movement: movement.apply_facing_impulse(velocity)

# Bloqueia o fim natural do active enquanto está avançando (anim paused).
# Após _stopped=true, retorna true → state encerra quando a anim termina.
# Relogio do golpe congela no freeze de viagem (pose pausada enquanto
# avanca) e volta a contar quando para na distancia/parede — igual a
# animacao fazia quando ela era o relogio. Total contado: 53f.
func _clock_paused() -> bool:
	return _anim_paused and not _stopped
