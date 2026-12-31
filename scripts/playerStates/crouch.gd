extends State
class_name CrouchState


#region Animation Settings

@export_group("Animation Settings")

@export var crouch_animation: String = "crouch"

#endregion


#region Attack Settings

@export_group("Attack Settings")

@export var light_input: StringName = &"lightAtk"
@export var heavy_input: StringName = &"heavyAtk"

#endregion


#region Hurtbox Settings

@export_group("Hurtboxes")

@export var standing_hurtbox: Hurtbox
@export var crouching_hurtbox: Hurtbox

#endregion


#region References

@export_group("References")

@export var attack_state: AttackState

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

#endregion


#region Initialization

func _ready() -> void:
	set_crouching_hurtbox(false)

	if attack_state == null:
		for child in get_parent().get_children():
			if child is AttackState:
				attack_state = child as AttackState
				break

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

	# Allow simultaneous crouch and attack inputs.
	if try_crouching_attack():
		return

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

	# Stop crouching when down is released.
	if not Input.is_action_pressed(player.crouch_input):
		player.update_ground_state()
		return

	# Check light and heavy attacks.
	if try_crouching_attack():
		return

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


#region Crouching Attacks

func try_crouching_attack() -> bool:
	if attack_state == null:
		return false

	if not player.can_use_ground_states():
		return false

	if not Input.is_action_pressed(player.crouch_input):
		return false

	# Crouching light attack.
	if InputMap.has_action(light_input):
		if Input.is_action_just_pressed(light_input):

			if attack_state.crouch_light_attack == null:
				push_warning(
					"CrouchState: Crouch Light AttackData not assigned."
				)
				return false

			if not attack_state.is_attack_allowed(
				attack_state.crouch_light_attack
			):
				return false

			attack_state.request_attack(&"crouch_light")

			transition_to("attack")
			return true

	# Crouching heavy attack.
	if InputMap.has_action(heavy_input):
		if Input.is_action_just_pressed(heavy_input):

			if attack_state.crouch_heavy_attack == null:
				push_warning(
					"CrouchState: Crouch Heavy AttackData not assigned."
				)
				return false

			if not attack_state.is_attack_allowed(
				attack_state.crouch_heavy_attack
			):
				return false

			attack_state.request_attack(&"crouch_heavy")

			transition_to("attack")
			return true

	return false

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
		# Fall back to idle if crouch animation is missing.
		player.play_animation(player.idle_animation)
		return

	if force_restart:
		player.anim.play(crouch_animation)
		player.anim.set_frame_and_progress(0, 0.0)
		return

	if player.anim.animation != crouch_animation:
		player.anim.play(crouch_animation)
		player.anim.set_frame_and_progress(0, 0.0)
		return

	if not player.anim.is_playing():
		if player.anim.sprite_frames.get_animation_loop(
			crouch_animation
		):
			player.anim.play(crouch_animation)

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
