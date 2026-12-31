extends State
class_name BlockState


#region Animation Settings

@export_group("Block Animations")

@export var standing_block_animation: String = "block"
@export var crouching_block_animation: String = "crouchblock"

@export_group("Crouch Recovery")

@export var skip_crouch_transition: bool = true

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

@onready var block_component: BlockComponent = (
	player.block_component
)

#endregion


#region Internal Variables

var was_crouch_blocking: bool = false

#endregion


#region State Functions

func Enter() -> void:
	was_crouch_blocking = false

	if block_component == null:
		return_to_movement()
		return

	if not block_component.is_blocking:
		return_to_movement()
		return

	was_crouch_blocking = (
		block_component.is_crouch_blocking
	)

	player.velocity.x = 0.0
	player.jump_horizontal_velocity = 0.0

	update_block_hurtbox()
	play_block_animation()


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if block_component == null:
		return_to_movement()
		return

	if player.is_dead or player.isStunned:
		block_component.end_block(true)
		return

	player.velocity.x = 0.0
	player.jump_horizontal_velocity = 0.0

	if block_component.is_blocking:
		was_crouch_blocking = (
			block_component.is_crouch_blocking
		)

		update_block_hurtbox()

	if block_component.blockstun_timer > 0.0:
		play_block_animation()
		return

	block_component.end_block()
	return_to_movement()


func Exit() -> void:
	if block_component:
		block_component.end_block(true)

	if not Input.is_action_pressed(player.crouch_input):
		set_crouch_hurtbox(false)

#endregion


#region Animation Handling

func play_block_animation() -> void:
	if player.anim == null:
		return

	var animation_name: String = standing_block_animation

	if block_component.is_crouch_blocking:
		animation_name = crouching_block_animation

	# Prevent restarting a finished block animation.
	if player.anim.animation == StringName(animation_name):
		return

	player.play_animation(animation_name)


func restore_crouch_animation() -> void:
	if player.anim == null:
		return

	if player.anim.sprite_frames == null:
		return

	var crouch_state: CrouchState = (
		fsm.states.get("crouch") as CrouchState
	)

	if crouch_state == null:
		return

	if fsm.current_state != crouch_state:
		return

	var animation_name: StringName = StringName(
		crouch_state.crouch_animation
	)

	if not player.anim.sprite_frames.has_animation(
		animation_name
	):
		return

	var frame_count: int = (
		player.anim.sprite_frames.get_frame_count(
			animation_name
		)
	)

	if frame_count <= 0:
		return

	# Return directly to the fully crouched pose.
	player.anim.play(animation_name)

	player.anim.set_frame_and_progress(
		frame_count - 1,
		0.0
	)

	player.anim.pause()

#endregion


#region Hurtbox Management

func update_block_hurtbox() -> void:
	if block_component == null:
		return

	set_crouch_hurtbox(
		block_component.is_crouch_blocking
	)


func set_crouch_hurtbox(enabled: bool) -> void:
	var crouch_state: CrouchState = (
		fsm.states.get("crouch") as CrouchState
	)

	if crouch_state:
		crouch_state.set_crouching_hurtbox(enabled)

#endregion


#region Movement Transitions

func return_to_movement() -> void:
	if player.is_dead or player.isStunned:
		return

	if not player.is_on_floor():
		transition_to("jump")
		return

	if Input.is_action_pressed(player.crouch_input):
		var restore_pose: bool = (
			was_crouch_blocking
			and skip_crouch_transition
		)

		transition_to("crouch")

		if restore_pose:
			restore_crouch_animation()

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
