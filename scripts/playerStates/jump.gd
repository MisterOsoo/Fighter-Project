extends State
class_name JumpState


#region Input Settings

@export_group("Input")

@export var jump_input: StringName = &"jump"
@export var light_input: StringName = &"lightAtk"
@export var heavy_input: StringName = &"heavyAtk"

#endregion


#region Animation Settings

@export_group("Animations")

@export var jump_start_animation: String = "jumpstart"
@export var jump_transition_animation: String = "jumptransition"
@export var fall_animation: String = "fall"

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
	if player == null:
		return

	sync_animation_settings()


func sync_animation_settings() -> void:
	player.jumpstart_animation = jump_start_animation
	player.jumptransition_animation = jump_transition_animation
	player.fall_animation = fall_animation

#endregion


#region State Functions

func Enter() -> void:
	if player.is_dead or player.isStunned:
		return

	sync_animation_settings()

	if player.is_on_floor():
		var direction: float = Input.get_axis(
			"ui_left",
			"ui_right"
		)

		player.start_jump(direction)


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if player.is_dead or player.isStunned:
		return

	if player.isAttacking:
		return

	if player.block_component:
		if player.block_component.is_blocking:
			return

	if player.dash_component:
		if player.dash_component.is_dashing:
			return

	if player.air_dash_component:
		if player.air_dash_component.is_air_dashing:
			return

	# Aerial movement.
	if not player.is_on_floor():
		if try_air_attack():
			return

		player.velocity.x = player.jump_horizontal_velocity

		update_jump_animation()
		return

	# Landing.
	player.is_jumping = false
	player.is_jump_transitioning = false
	player.jump_transition_finished = false

	var direction: float = Input.get_axis(
		"ui_left",
		"ui_right"
	)

	if is_zero_approx(direction):
		transition_to("idle")
	else:
		transition_to("move")


func Exit() -> void:
	pass

#endregion


#region Air Attack Handling

func try_air_attack() -> bool:
	if attack_state == null:
		return false

	if InputMap.has_action(light_input):
		if Input.is_action_just_pressed(light_input):
			if attack_state.air_light_attack == null:
				return false

			attack_state.request_attack(&"light")
			transition_to("attack")
			return true

	if InputMap.has_action(heavy_input):
		if Input.is_action_just_pressed(heavy_input):
			if attack_state.air_heavy_attack == null:
				return false

			attack_state.request_attack(&"heavy")
			transition_to("attack")
			return true

	return false

#endregion


#region Animation Handling

func update_jump_animation() -> void:
	if player.anim == null or player.anim.sprite_frames == null:
		return

	# Ascending.
	# BasePlayer.start_jump() already starts this animation.
	# Only play it again if another animation replaced it.
	if player.velocity.y < 0.0:
		if not player.is_jump_transitioning:
			if not player.jump_transition_finished:
				if player.anim.animation != jump_start_animation:
					player.play_animation(
						jump_start_animation
					)

		return

	# Reaching the peak of the jump.
	if not player.is_jump_transitioning:
		if not player.jump_transition_finished:

			if player.anim.sprite_frames.has_animation(
				jump_transition_animation
			):
				player.is_jump_transitioning = true

				player.play_animation(
					jump_transition_animation
				)

				return

			# Skip missing transition animation.
			player.jump_transition_finished = true

	# Wait for transition animation to finish.
	if player.is_jump_transitioning:
		return

	# Falling.
	if player.jump_transition_finished:
		if player.anim.animation != fall_animation:
			player.play_animation(
				fall_animation
			)

#endregion
