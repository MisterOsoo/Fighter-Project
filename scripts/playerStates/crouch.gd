extends State
class_name CrouchState


#region Animation Settings

@export_group("Animation Settings")

@export var crouch_animation: String = "crouch"

#endregion


#region Attack Settings

@export_group("Attack Settings")

@export var heavy_input: StringName = &"heavyAtk"

#endregion


#region Hurtbox Settings

@export_group("Hurtboxes")

@export var standing_hurtbox: Hurtbox
@export var crouching_hurtbox: Hurtbox

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

#endregion


#region Initialization

func _ready() -> void:
	set_crouching_hurtbox(false)

#endregion


#region State Functions

func Enter() -> void:
	if player.is_dead:
		return

	player.velocity.x = 0.0
	player.jump_horizontal_velocity = 0.0

	# Reset airborne animation flags.
	player.is_jumping = false
	player.is_jump_transitioning = false
	player.jump_transition_finished = false

	set_crouching_hurtbox(true)

	play_crouch_animation(true)


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if player.is_dead:
		return

	if player.isStunned or player.isAttacking:
		return

	if not player.is_on_floor():
		transition_to("jump")
		return

	player.velocity.x = 0.0
	player.jump_horizontal_velocity = 0.0

	# Crouching heavy attack.
	if InputMap.has_action(heavy_input):
		if Input.is_action_just_pressed(heavy_input):
			request_crouch_heavy()
			return

	# Return to normal movement.
	if not Input.is_action_pressed(player.crouch_input):
		player.update_ground_state()
		return

	# Restore the crouch animation if another
	# animation overwrites it.
	play_crouch_animation()


func Exit() -> void:
	var keep_crouching: bool = (
		player.block_component != null
		and player.block_component.is_blocking
		and player.block_component.is_crouch_blocking
	)

	if not keep_crouching:
		set_crouching_hurtbox(false)

#endregion


#region Animation Handling

func play_crouch_animation(
	force_restart: bool = false
) -> void:
	if player.anim == null:
		return

	if player.anim.sprite_frames == null:
		return

	if not player.anim.sprite_frames.has_animation(
		crouch_animation
	):
		if force_restart:
			push_warning(
				"CrouchState: Missing animation: "
				+ crouch_animation
			)

		return

	# Force the correct animation upon entering crouch.
	if force_restart:
		player.anim.play(crouch_animation)
		player.anim.set_frame_and_progress(0, 0.0)
		return

	# Restore crouching if another animation
	# has overridden it.
	if player.anim.animation != crouch_animation:
		player.anim.play(crouch_animation)
		player.anim.set_frame_and_progress(0, 0.0)
		return

	# Restart stopped looping animations.
	# Non-looping crouches can hold their final pose.
	if not player.anim.is_playing():
		if player.anim.sprite_frames.get_animation_loop(
			crouch_animation
		):
			player.anim.play(crouch_animation)

#endregion


#region Crouch Attack

func request_crouch_heavy() -> void:
	if player == null or player.fsm == null:
		return

	var attack_state: AttackState = null

	for child in player.fsm.get_children():
		if child is AttackState:
			attack_state = child as AttackState
			break

	if attack_state == null:
		push_warning(
			"CrouchState: AttackState not found."
		)
		return

	if attack_state.crouch_heavy_attack == null:
		push_warning(
			"CrouchState: Crouch Heavy AttackData not assigned."
		)
		return

	attack_state.request_attack(&"crouch_heavy")
	transition_to("attack")

#endregion


#region Hurtbox Management

func set_crouching_hurtbox(enabled: bool) -> void:
	set_hurtbox_active(standing_hurtbox, not enabled)
	set_hurtbox_active(crouching_hurtbox, enabled)


func set_hurtbox_active(
	hurtbox: Hurtbox,
	enabled: bool
) -> void:
	if hurtbox == null:
		return

	for child in hurtbox.get_children():
		if child is CollisionShape2D:
			var collision: CollisionShape2D = (
				child as CollisionShape2D
			)

			collision.set_deferred(
				"disabled",
				not enabled
			)

	hurtbox.set_deferred("monitoring", enabled)
	hurtbox.set_deferred("monitorable", enabled)

#endregion
