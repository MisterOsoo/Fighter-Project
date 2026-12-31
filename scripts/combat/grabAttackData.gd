extends Resource
class_name GrabAttackData


#region Grab Information

@export_group("Grab Information")

@export var grab_name: String = "Basic Grab"

#endregion


#region Animation Settings

@export_group("Attacker Animation")

@export var execution_animation: StringName = &"grabThrow"

@export_group("Victim Animation")

@export var grabbed_animation: StringName = &"grabbed"

@export var fallback_animation: StringName = &"hurt"

#endregion


#region Victim Settings

@export_group("Victim Settings")

@export var initial_offset: Vector2 = Vector2(20, 0)

@export_range(-360.0, 360.0, 1.0)
var initial_rotation: float = 0.0

@export var face_attacker: bool = true

@export var mirror_with_attacker: bool = true

@export var disable_body_collision: bool = true

@export var disable_hurtboxes: bool = true

#endregion


#region Grab Frames

@export_group("Grab Frames")

@export var grab_frames: Array[GrabFrameData] = []

#endregion


#region Release Settings

@export_group("Release Settings")

@export_range(0, 200, 1)
var release_frame: int = 5

@export var release_offset: Vector2 = Vector2(25, 0)

@export var release_in_front: bool = true

#endregion


#region Release Damage

@export_group("Release Damage")

@export var damage_on_release: bool = true

@export_range(0, 1000, 1)
var release_damage: int = 20

#endregion


#region Knockback Settings

@export_group("Knockback")

@export var knockback: float = 250.0

@export_range(0.0, 3.0, 0.01)
var knockback_duration: float = 0.25

@export var knockup: float = 150.0

@export_range(0.0, 5.0, 0.01)
var hitstun_duration: float = 0.4

#endregion


#region Launch Settings

@export_group("Launch Settings")

@export var launch_gravity_multiplier: float = 1.0

@export var launch_max_fall_speed: float = 250.0

#endregion


#region Ground Slam Settings

@export_group("Ground Slam")

@export var ground_slam: bool = false

@export var ground_slam_speed: float = 400.0

@export var ground_bounce: bool = false

@export var ground_bounce_speed: float = 230.0

@export var ground_bounce_hitstun: float = 0.6

#endregion


#region Release Effects

@export_group("Release Effects")

@export var enable_hitstop: bool = true

@export_range(0.0, 1.0, 0.01)
var hitstop_duration: float = 0.08

@export var enable_screen_shake: bool = true

@export var shake_strength: float = 5.0

@export var shake_duration: float = 0.15

#endregion


#region Frame Helpers

func get_frame_data(
	frame: int
) -> GrabFrameData:
	for data in grab_frames:
		if data == null:
			continue

		if data.animation_frame == frame:
			return data

	return null


func get_active_frame_data(
	frame: int
) -> GrabFrameData:
	var result: GrabFrameData = null

	for data in grab_frames:
		if data == null:
			continue

		if data.animation_frame > frame:
			continue

		if result == null:
			result = data
			continue

		if data.animation_frame > result.animation_frame:
			result = data

	return result


func get_mirrored_offset(
	offset: Vector2,
	facing_direction: int
) -> Vector2:
	if not mirror_with_attacker:
		return offset

	return Vector2(
		offset.x * facing_direction,
		offset.y
	)


func get_release_impulse(
	facing_direction: int
) -> Vector2:
	var direction: int = facing_direction

	if not release_in_front:
		direction *= -1

	var vertical_impulse: float = -knockup

	if ground_slam:
		vertical_impulse = ground_slam_speed

	return Vector2(
		knockback * direction,
		vertical_impulse
	)

#endregion
