extends Resource
class_name GrabFrameData


#region Frame Settings

@export_group("Frame Settings")

@export_range(0, 200, 1)
var animation_frame: int = 0

#endregion


#region Victim Position

@export_group("Victim Position")

@export var victim_offset: Vector2 = Vector2.ZERO

@export_range(-360.0, 360.0, 1.0)
var victim_rotation: float = 0.0

@export var flip_victim: bool = false

@export var victim_in_front: bool = true

#endregion


#region Victim Animation

@export_group("Victim Animation")

@export var override_victim_animation: bool = false

@export var victim_animation: StringName = &"grabbed"

@export_range(0, 200, 1)
var victim_animation_frame: int = 0

#endregion


#region Damage Settings

@export_group("Damage Settings")

@export var deal_damage: bool = false

@export_range(0, 1000, 1)
var damage: int = 10

#endregion


#region Hit Effects

@export_group("Hit Effects")

@export var enable_hitstop: bool = false

@export_range(0.0, 1.0, 0.01)
var hitstop_duration: float = 0.05

@export var enable_screen_shake: bool = false

@export var shake_strength: float = 3.0

@export var shake_duration: float = 0.1

#endregion
