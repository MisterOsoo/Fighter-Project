extends Node
class_name DashComponent

signal dash_started
signal dash_finished


#region Dash Settings

@export_group("Forward Dash")
@export var forward_dash_speed: float = 350.0
@export var forward_dash_duration: float = 0.15

@export_group("Backward Dash")
@export var backward_dash_speed: float = 450.0
@export var backward_dash_duration: float = 0.20

@export_group("Dash Cooldown")
@export var dash_cooldown: float = 0.25

#endregion


#region Dash Buffer Settings

@export_group("Dash Input Buffer")

@export var enable_dash_buffer: bool = true

@export_range(1, 30, 1)
var dash_buffer_frames: int = 10

#endregion


#region Run Settings

@export_group("Run Settings")

@export var enable_running: bool = true
@export var enable_dash_button_running: bool = true

#endregion


#region Input Settings

@export_group("Input Settings")

@export var dash_input: StringName = &"dash"
@export var left_input: StringName = &"ui_left"
@export var right_input: StringName = &"ui_right"

@export_range(0.05, 0.5, 0.01)
var double_tap_window: float = 0.25

#endregion


#region Animation Settings

@export_group("Animation")

@export var forward_dash_animation: String = "dashforward"
@export var backward_dash_animation: String = "dashback"

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent() as BasePlayer
)

#endregion


#region Internal Variables

var is_dashing: bool = false
var dash_direction: int = 1

var dash_timer: float = 0.0
var cooldown_timer: float = 0.0

var last_tap_direction: int = 0
var tap_timer: float = 0.0

var requested_direction: int = 1

var current_dash_speed: float = 0.0
var current_dash_duration: float = 0.0

var is_forward_dash: bool = true
var run_after_dash: bool = false

var dash_started_with_button: bool = false

#endregion


#region Dash Buffer Variables

var buffered_dash_direction: int = 0
var buffer_frames_remaining: int = 0
var buffered_run_request: bool = false
var buffered_dash_button: bool = false

#endregion


#region Physics

func _physics_process(delta: float) -> void:
	if player == null:
		return

	cooldown_timer = maxf(
		cooldown_timer - delta,
		0.0
	)

	tap_timer = maxf(
		tap_timer - delta,
		0.0
	)

	# Clear buffered inputs when interrupted.
	if is_dash_interrupted():
		clear_dash_buffer()
		clear_double_tap()

		if is_dashing:
			stop_dash()

		return

	if not enable_dash_buffer:
		clear_dash_buffer()

	update_dash_buffer()

	# Continue reading inputs during dashes
	# and during dash cooldown.
	handle_dash_input()

	# Cancel buffered running if direction is released.
	if buffered_run_request:
		if get_input_direction() != buffered_dash_direction:
			buffered_run_request = false

		elif buffered_dash_button:
			if not is_dash_button_held():
				buffered_run_request = false

	# Active dash.
	if is_dashing:
		update_run_request()

		dash_timer -= delta

		if dash_timer <= 0.0:
			finish_dash()

		return

	# Execute a buffered dash when available.
	try_execute_buffered_dash()

#endregion


#region Input Handling

func handle_dash_input() -> void:
	if not player.is_on_floor():
		return

	var input_direction: int = get_input_direction()

	# Dedicated dash button.
	if InputMap.has_action(dash_input):
		if Input.is_action_just_pressed(dash_input):
			var direction: int = input_direction

			# Running requires an actual forward input.
			var wants_to_run: bool = (
				enable_running
				and enable_dash_button_running
				and input_direction != 0
				and input_direction == get_facing_direction()
			)

			# Neutral dash defaults to forward.
			if direction == 0:
				direction = get_facing_direction()

			request_dash(
				direction,
				wants_to_run,
				true
			)

			clear_double_tap()
			return

	check_double_tap()


func get_input_direction() -> int:
	var axis: float = Input.get_axis(
		left_input,
		right_input
	)

	if axis > 0.0:
		return 1

	if axis < 0.0:
		return -1

	return 0


func get_facing_direction() -> int:
	if player:
		return 1 if player.facing_direction >= 0 else -1

	return 1


func is_dash_button_held() -> bool:
	if not InputMap.has_action(dash_input):
		return false

	return Input.is_action_pressed(dash_input)


func check_double_tap() -> void:
	var direction: int = 0

	if Input.is_action_just_pressed(right_input):
		direction = 1

	elif Input.is_action_just_pressed(left_input):
		direction = -1

	if direction == 0:
		return

	if direction == last_tap_direction and tap_timer > 0.0:
		var wants_to_run: bool = (
			enable_running
			and direction == get_facing_direction()
		)

		request_dash(
			direction,
			wants_to_run,
			false
		)

		clear_double_tap()

	else:
		last_tap_direction = direction
		tap_timer = double_tap_window


func clear_double_tap() -> void:
	last_tap_direction = 0
	tap_timer = 0.0

#endregion


#region Run Handling

func update_run_request() -> void:
	if not run_after_dash:
		return

	if not enable_running:
		run_after_dash = false
		return

	if not is_forward_dash:
		run_after_dash = false
		return

	# Forward direction must remain held.
	if get_input_direction() != dash_direction:
		run_after_dash = false
		return

	# Button-initiated running requires the
	# dash button to remain held through the dash.
	if dash_started_with_button:
		if not enable_dash_button_running:
			run_after_dash = false
			return

		if not is_dash_button_held():
			run_after_dash = false
			return

#endregion


#region Dash Requests

func request_dash(
	direction: int,
	wants_to_run: bool = false,
	using_dash_button: bool = false
) -> void:
	if player == null or player.fsm == null:
		return

	if is_dash_interrupted():
		return

	direction = 1 if direction >= 0 else -1

	# Execute immediately when available.
	if can_dash():
		execute_dash(
			direction,
			wants_to_run,
			using_dash_button
		)
		return

	# Buffer inputs during an active dash
	# or its remaining cooldown.
	if enable_dash_buffer:
		if is_dashing or cooldown_timer > 0.0:
			buffer_dash(
				direction,
				wants_to_run,
				using_dash_button
			)


func execute_dash(
	direction: int,
	wants_to_run: bool,
	using_dash_button: bool = false
) -> void:
	if not can_dash():
		return

	if player.fsm == null:
		return

	requested_direction = direction

	clear_dash_buffer()
	clear_double_tap()

	# Restart the dash directly if chaining
	# while already inside DashState.
	if player.fsm.current_state is DashState:
		start_dash(requested_direction)
	else:
		player.fsm.transition_to("dash")

	if not is_dashing:
		return

	dash_started_with_button = using_dash_button

	run_after_dash = (
		enable_running
		and wants_to_run
		and is_forward_dash
		and get_input_direction() == direction
	)

	update_run_request()

#endregion


#region Dash Buffer

func buffer_dash(
	direction: int,
	wants_to_run: bool,
	using_dash_button: bool = false
) -> void:
	buffered_dash_direction = direction

	buffer_frames_remaining = dash_buffer_frames

	buffered_run_request = (
		wants_to_run
		and enable_running
	)

	buffered_dash_button = using_dash_button

	# A new dash takes priority over running.
	run_after_dash = false


func update_dash_buffer() -> void:
	if buffer_frames_remaining <= 0:
		return

	buffer_frames_remaining -= 1

	if buffer_frames_remaining <= 0:
		clear_dash_buffer()


func try_execute_buffered_dash() -> bool:
	if not enable_dash_buffer:
		return false

	if buffer_frames_remaining <= 0:
		return false

	if buffered_dash_direction == 0:
		return false

	if not can_dash():
		return false

	var direction: int = buffered_dash_direction
	var wants_to_run: bool = buffered_run_request
	var using_dash_button: bool = buffered_dash_button

	execute_dash(
		direction,
		wants_to_run,
		using_dash_button
	)

	return is_dashing


func clear_dash_buffer() -> void:
	buffered_dash_direction = 0
	buffer_frames_remaining = 0
	buffered_run_request = false
	buffered_dash_button = false


func has_buffered_dash() -> bool:
	return (
		buffer_frames_remaining > 0
		and buffered_dash_direction != 0
	)

#endregion


#region Dash Eligibility

func is_dash_interrupted() -> bool:
	if player == null:
		return true

	if player.is_dead:
		return true

	if player.isStunned:
		return true

	if player.isAttacking:
		return true

	if player.knockback_timer > 0.0:
		return true

	if player.block_component:
		if player.block_component.is_blocking:
			return true

		if player.block_component.is_guard_broken:
			return true

	if player.air_dash_component:
		if player.air_dash_component.is_air_dashing:
			return true

	return false


func can_dash() -> bool:
	if player == null:
		return false

	if not player.is_on_floor():
		return false

	if is_dash_interrupted():
		return false

	if is_dashing:
		return false

	if cooldown_timer > 0.0:
		return false

	return true

#endregion


#region Dash Logic

func start_dash(direction: int) -> void:
	if not can_dash():
		return

	is_dashing = true
	run_after_dash = false
	dash_started_with_button = false

	dash_direction = 1 if direction >= 0 else -1

	is_forward_dash = (
		dash_direction == get_facing_direction()
	)

	if is_forward_dash:
		current_dash_speed = forward_dash_speed
		current_dash_duration = forward_dash_duration
	else:
		current_dash_speed = backward_dash_speed
		current_dash_duration = backward_dash_duration

	dash_timer = current_dash_duration
	cooldown_timer = dash_cooldown

	clear_double_tap()

	# Restart the animation when chaining dashes.
	if player.anim and player.anim.sprite_frames:
		var animation_name: String = get_dash_animation()

		if player.anim.sprite_frames.has_animation(
			animation_name
		):
			player.anim.play(animation_name)
			player.anim.set_frame_and_progress(0, 0.0)

	dash_started.emit()


func apply_dash_velocity() -> void:
	if player == null or not is_dashing:
		return

	player.velocity.x = (
		dash_direction * current_dash_speed
	)


func finish_dash() -> void:
	var should_run: bool = (
		run_after_dash
		and is_forward_dash
		and enable_running
	)

	var direction: int = dash_direction

	stop_dash()

	# Buffered dashes have priority over running.
	if has_buffered_dash():
		try_execute_buffered_dash()
		return

	if not should_run:
		return

	if not player.can_use_ground_states():
		return

	if Input.is_action_pressed(player.crouch_input):
		return

	if player.fsm == null:
		return

	if not player.fsm.current_state is DashState:
		return

	if direction != get_facing_direction():
		return

	player.fsm.transition_to("move")

	var move_state: MoveState = (
		player.fsm.current_state as MoveState
	)

	if move_state:
		move_state.begin_run(direction)


func stop_dash() -> void:
	if not is_dashing:
		return

	is_dashing = false
	run_after_dash = false
	dash_started_with_button = false
	dash_timer = 0.0

	if player:
		player.velocity.x = 0.0

	dash_finished.emit()


func get_dash_animation() -> String:
	if is_forward_dash:
		return forward_dash_animation

	return backward_dash_animation

#endregion
