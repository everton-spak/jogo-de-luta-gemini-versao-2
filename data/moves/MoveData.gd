class_name MoveData
extends Resource

# Dados de um golpe (Fase D). Um arquivo .tres por golpe nesta pasta:
# balancear = editar o .tres, sem tocar em código. O State aplica estes
# valores em _on_initialized() quando move_data está setado na cena.

@export_group("Lifecycle Frames")
@export var startup_frames: int = 3
@export var active_frames: int = 0
@export var recovery_frames: int = 0

@export_group("Animação")
@export var animation_name: String = ""
@export var recovery_state: String = ""
@export var charge_pause_frame: int = -1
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
@export var recovery_time: float = 0.0
