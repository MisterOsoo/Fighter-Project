extends State
class_name AirDashState


#region Input Settings

@export_group("Input")

@export var light_input: StringName = &"lightAtk"
@export var heavy_input: StringName = &"heavyAtk"

#endregion


#region Attack Buffer Settings

@export_group("Air Attack Buffer")

@export var enable_attack_buffer: bool = true

@export_range(1, 30, 1)
var attack_buffer_frames: int = 8

#endregion


#region References

@export_group("References")

@export var attack_state: AttackState

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

@onready var air_dash_component: AirDashComponent = (
	player.air_dash_component
)

#endregion


#region Internal Variables

var buffered_attack: StringName = &""
var buffer_frames_remaining: int = 0

#endregion


#region Initialization

func _ready() -> void:
	if attack_state == null:
		for child in get_parent().get_children():
			if child is AttackState:
				attack_state = child as AttackState
				break

#endregion


#region State Functions

func Enter() -> void:
	clear_attack_buffer()

	if air_dash_component == null:
		transition_to("jump")
		return

	air_dash_component.start_air_dash(
		air_dash_component.requested_direction
	)

	if not air_dash_component.is_air_dashing:
		transition_to("jump")
		return

	player.play_animation(
		air_dash_component.get_dash_animation()
	)

	if enable_attack_buffer:
		check_attack_input()


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if air_dash_component == null:
		return

	if player.is_dead or player.isStunned:
		clear_attack_buffer()
		return

	if player.is_on_floor():
		clear_attack_buffer()
		return_to_airborne_state()
		return

	# Continue detecting attack inputs during the dash.
	if enable_attack_buffer:
		update_attack_buffer()
		check_attack_input()

	# Air dash has finished.
	if not air_dash_component.is_air_dashing:

		# Allow an attack pressed on the exact frame
		# the air dash finishes.
		if not enable_attack_buffer:
			check_attack_input()

		# Buffered attacks take priority over falling.
		if try_buffered_attack():
			return

		return_to_airborne_state()
		return

	# BasePlayer handles air dash movement.
	player.play_animation(
		air_dash_component.get_dash_animation()
	)


func Exit() -> void:
	clear_attack_buffer()

	if air_dash_component:
		if air_dash_component.is_air_dashing:
			air_dash_component.stop_air_dash()

#endregion


#region Attack Input

func check_attack_input() -> void:
	if attack_state == null:
		return

	if InputMap.has_action(light_input):
		if Input.is_action_just_pressed(light_input):
			if attack_state.air_light_attack != null:
				buffer_attack(&"light")

	if InputMap.has_action(heavy_input):
		if Input.is_action_just_pressed(heavy_input):
			if attack_state.air_heavy_attack != null:
				buffer_attack(&"heavy")

#endregion


#region Attack Buffer

func buffer_attack(attack_type: StringName) -> void:
	buffered_attack = attack_type
	buffer_frames_remaining = attack_buffer_frames


func update_attack_buffer() -> void:
	if buffer_frames_remaining <= 0:
		return

	buffer_frames_remaining -= 1

	if buffer_frames_remaining <= 0:
		clear_attack_buffer()


func clear_attack_buffer() -> void:
	buffered_attack = &""
	buffer_frames_remaining = 0


func try_buffered_attack() -> bool:
	if buffered_attack == &"":
		return false

	if attack_state == null:
		return false

	if player.is_dead or player.isStunned:
		return false

	if player.is_on_floor():
		return false

	if player.isAttacking:
		return false

	if player.block_component:
		if player.block_component.is_blocking:
			return false

		if player.block_component.is_guard_broken:
			return false

	var attack_type: StringName = buffered_attack

	clear_attack_buffer()

	attack_state.request_attack(attack_type)

	transition_to("attack")

	return fsm.current_state == attack_state

#endregion


#region State Transitions

func return_to_airborne_state() -> void:
	if player.is_dead or player.isStunned:
		return

	if not player.is_on_floor():
		transition_to("jump")
		return

	var direction: float = Input.get_axis(
		"ui_left",
		"ui_right"
	)

	if is_zero_approx(direction):
		transition_to("idle")
	else:
		transition_to("move")

#endregion
