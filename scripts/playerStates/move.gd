extends State
class_name MoveState


#region Movement Settings

@export_group("Movement")

@export var acceleration: float = 1200.0

@export_range(1.0, 1000.0, 1.0, "or_greater")
var run_speed: float = 200.0

@export var left_input: StringName = &"ui_left"
@export var right_input: StringName = &"ui_right"
@export var jump_input: StringName = &"jump"

#endregion


#region Animation Settings

@export_group("Animations")

@export var walk_forward_animation: String = "walkForward"
@export var walk_backward_animation: String = "walkBackward"
@export var run_forward_animation: String = "run"

#endregion


#region Run State

var is_running: bool = false
var run_direction: int = 0

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

@onready var attack_state: AttackState = (
	get_parent().get_node_or_null("attack") as AttackState
)

#endregion


#region State Functions

func Enter() -> void:
	if not player.can_use_ground_states():
		return

	update_movement_animation()


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(delta: float) -> void:
	if not player.can_use_ground_states():
		return

	# Crouching.
	if Input.is_action_pressed(player.crouch_input):
		player.velocity.x = 0.0
		player.jump_horizontal_velocity = 0.0

		transition_to("crouch")
		return

	# Light and heavy attacks.
	if attack_state:
		if Input.is_action_just_pressed(
			attack_state.light_input
		):
			attack_state.request_attack(&"light")
			transition_to("attack")
			return

		if Input.is_action_just_pressed(
			attack_state.heavy_input
		):
			attack_state.request_attack(&"heavy")
			transition_to("attack")
			return

	# Jump.
	if Input.is_action_just_pressed(jump_input):
		transition_to("jump")
		return

	# Horizontal movement.
	var direction: float = Input.get_axis(
		left_input,
		right_input
	)

	if is_zero_approx(direction):
		player.velocity.x = 0.0
		transition_to("idle")
		return

	# Forward running only.
	if is_running:
		if (
			signf(direction) == run_direction
			and run_direction == player.facing_direction
		):
			player.velocity.x = run_direction * run_speed

			update_movement_animation()
			return

		# Stop running if direction changes
		# or the opponent crosses behind us.
		stop_running()
		player.velocity.x = 0.0

	# Normal walking movement.
	player.velocity.x = move_toward(
		player.velocity.x,
		direction * player.speed,
		acceleration * delta
	)

	update_movement_animation()


func Exit() -> void:
	stop_running()

#endregion


#region Run Handling

func begin_run(direction: int) -> void:
	var input_direction: float = Input.get_axis(
		left_input,
		right_input
	)

	if signf(input_direction) != direction:
		return

	# Prevent backward running.
	if direction != player.facing_direction:
		return

	if not player.can_use_ground_states():
		return

	is_running = true
	run_direction = direction

	player.velocity.x = run_direction * run_speed

	update_movement_animation()


func stop_running() -> void:
	is_running = false
	run_direction = 0

#endregion


#region Animation Handling

func update_movement_animation() -> void:
	if player == null or player.anim == null:
		return

	var direction: float = Input.get_axis(
		left_input,
		right_input
	)

	if is_zero_approx(direction):
		return

	var relative_direction: float = (
		direction * player.facing_direction
	)

	# Forward running animation.
	if is_running and relative_direction > 0.0:
		if player.anim.sprite_frames:
			if player.anim.sprite_frames.has_animation(
				run_forward_animation
			):
				player.play_animation(run_forward_animation)
				return

	# Normal walking animations.
	if relative_direction > 0.0:
		player.play_animation(walk_forward_animation)
	else:
		player.play_animation(walk_backward_animation)

#endregion
