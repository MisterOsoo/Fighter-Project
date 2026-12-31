extends Node


#region Hitstop Settings

var hitstop_timer: SceneTreeTimer
var hitstop_end_time_msec: int = 0

var hitstop_active: bool = false

#endregion


#region Hitstop Input Settings

@export_group("Hitstop Input Buffer")

@export var enable_hitstop_input_buffer: bool = true

@export var buffer_jump_inputs: bool = true
@export var buffer_light_inputs: bool = true
@export var buffer_heavy_inputs: bool = true

@export var debug_hitstop_inputs: bool = true

#endregion


#region Screen Shake Settings

var shake_camera: Camera2D

var shake_strength: float = 0.0
var shake_duration: float = 0.0
var shake_timer: float = 0.0

var shake_offset: Vector2 = Vector2.ZERO

#endregion


#region Initialization

func _ready() -> void:
	# Allow CombatEffects to receive input
	# while the scene tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

#endregion


#region Hitstop

func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return

	# Ignore unrelated game pauses.
	if get_tree().paused and not hitstop_active:
		return

	var current_time: int = Time.get_ticks_msec()

	var requested_end: int = (
		current_time + int(duration * 1000.0)
	)

	# Allow additional hits to extend hitstop.
	hitstop_end_time_msec = maxi(
		hitstop_end_time_msec,
		requested_end
	)

	if hitstop_active:
		return

	hitstop_active = true

	get_tree().paused = true

	_run_hitstop()


func _run_hitstop() -> void:
	while Time.get_ticks_msec() < hitstop_end_time_msec:
		await get_tree().process_frame

	hitstop_active = false
	hitstop_end_time_msec = 0

	get_tree().paused = false


func is_hitstop_active() -> bool:
	return hitstop_active

#endregion


#region Hitstop Input Detection

func _input(event: InputEvent) -> void:
	if not enable_hitstop_input_buffer:
		return

	if not hitstop_active:
		return

	if event.is_echo():
		return

	# Find the currently active player.
	var player: BasePlayer = (
		get_tree().get_first_node_in_group(
			"player"
		) as BasePlayer
	)

	if player == null:
		return

	if player.is_dead or player.isStunned:
		return

	if player.fsm == null:
		return

	# Only buffer combat inputs during an attack.
	var attack_state: AttackState = (
		player.fsm.current_state as AttackState
	)

	if attack_state == null:
		return

	if attack_state.current_attack == null:
		return

	check_jump_buffer(event, attack_state)
	check_attack_buffer(event, attack_state)

#endregion


#region Jump Buffer

func check_jump_buffer(
	event: InputEvent,
	attack_state: AttackState
) -> void:
	if not buffer_jump_inputs:
		return

	if not attack_state.current_attack.jump_cancelable:
		return

	if not InputMap.has_action(
		attack_state.jump_input
	):
		return

	if not event.is_action_pressed(
		attack_state.jump_input
	):
		return

	# Store the jump until AttackState
	# can evaluate its cancel conditions.
	attack_state.jump_buffered = true

	attack_state.jump_buffer_remaining = (
		attack_state.jump_buffer_frames + 1
	)

	if debug_hitstop_inputs:
		print(
			"[CombatEffects] Jump buffered during hitstop."
		)

#endregion


#region Attack Buffer

func check_attack_buffer(
	event: InputEvent,
	attack_state: AttackState
) -> void:
	# Light attack.
	if buffer_light_inputs:
		if InputMap.has_action(attack_state.light_input):
			if event.is_action_pressed(
				attack_state.light_input
			):
				attack_state.buffer_input(&"light")

				if debug_hitstop_inputs:
					print(
						"[CombatEffects] Light buffered during hitstop."
					)

				return

	# Heavy attack.
	if buffer_heavy_inputs:
		if InputMap.has_action(attack_state.heavy_input):
			if event.is_action_pressed(
				attack_state.heavy_input
			):
				attack_state.buffer_input(&"heavy")

				if debug_hitstop_inputs:
					print(
						"[CombatEffects] Heavy buffered during hitstop."
					)

				return

#endregion


#region Screen Shake

func screen_shake(
	strength: float,
	duration: float = 0.2
) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return

	var camera: Camera2D = (
		get_viewport().get_camera_2d()
	)

	if camera == null:
		return

	# Reset previous shake if the camera changed.
	if shake_camera != camera:
		_reset_camera_offset()
		shake_camera = camera

	shake_strength = maxf(shake_strength, strength)

	shake_duration = duration
	shake_timer = duration


func _process(delta: float) -> void:
	# Preserve the original screen shake behavior.
	# Only input detection continues during hitstop.
	if get_tree().paused:
		return

	if not is_instance_valid(shake_camera):
		shake_camera = null
		shake_offset = Vector2.ZERO
		return

	if shake_timer <= 0.0:
		_reset_camera_offset()
		shake_camera = null
		return

	shake_timer -= delta

	# Remove the previous shake before applying
	# the new one.
	shake_camera.offset -= shake_offset

	var intensity: float = clampf(
		shake_timer / maxf(shake_duration, 0.001),
		0.0,
		1.0
	)

	shake_offset = Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	) * shake_strength * intensity

	shake_camera.offset += shake_offset


func _reset_camera_offset() -> void:
	if is_instance_valid(shake_camera):
		shake_camera.offset -= shake_offset

	shake_offset = Vector2.ZERO

#endregion
