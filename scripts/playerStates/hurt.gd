extends State
class_name HurtState


#region Animation Settings

@export_group("Hurt Animation")

@export var hurt_animation: String = "hurt"

@export var crouch_hurt_animation: String = "crouchHurt"

@export var use_crouch_hurt_animation: bool = true

#endregion


#region Flash Settings

@export_group("Hit Flash")

@export var enable_hit_flash: bool = true
@export var flash_color: Color = Color(1.0, 0.5, 0.5, 1.0)
@export var flash_duration: float = 0.08

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

@onready var crouch_state: CrouchState = (
	get_parent().get_node_or_null("crouch") as CrouchState
)

#endregion


#region Internal Variables

var flash_timer: float = 0.0
var original_modulate: Color = Color.WHITE

var hurt_animation_finished: bool = false
var current_hurt_animation: String = ""

var pending_crouch_hit: bool = false
var is_crouch_hurt: bool = false

#endregion


#region Initialization

func _ready() -> void:
	if player.visuals:
		original_modulate = player.visuals.modulate

	if player.anim:
		if not player.anim.animation_finished.is_connected(
			_on_animation_finished
		):
			player.anim.animation_finished.connect(
				_on_animation_finished
			)

	connect_hurtbox_signals()


func connect_hurtbox_signals() -> void:
	if crouch_state == null:
		return

	if crouch_state.crouching_hurtbox:
		var crouching: Hurtbox = (
			crouch_state.crouching_hurtbox
		)

		if not crouching.damage_received.is_connected(
			_on_crouching_damage_received
		):
			crouching.damage_received.connect(
				_on_crouching_damage_received
			)

	if crouch_state.standing_hurtbox:
		var standing: Hurtbox = (
			crouch_state.standing_hurtbox
		)

		if not standing.damage_received.is_connected(
			_on_standing_damage_received
		):
			standing.damage_received.connect(
				_on_standing_damage_received
			)

#endregion


#region Hurtbox Detection

func _on_crouching_damage_received(_amount: int) -> void:
	pending_crouch_hit = true

	call_deferred("clear_pending_hit")


func _on_standing_damage_received(_amount: int) -> void:
	pending_crouch_hit = false


func clear_pending_hit() -> void:
	pending_crouch_hit = false

#endregion


#region State Functions

func Enter() -> void:
	if player.is_dead:
		return

	player.isAttacking = false
	hurt_animation_finished = false

	# Remember which hurtbox received the attack.
	is_crouch_hurt = (
		pending_crouch_hit
		and player.is_on_floor()
		and not player.is_launched
	)

	pending_crouch_hit = false

	update_hurtbox()
	play_hurt_animation()
	start_hit_flash()


func Update(delta: float) -> void:
	update_hit_flash(delta)


func PhysicsUpdate(_delta: float) -> void:
	if player.is_dead:
		return

	# Switch to normal hurt if launched into the air.
	if is_crouch_hurt:
		if player.is_launched or not player.is_on_floor():
			switch_to_normal_hurt()

	# Keep the final hurt frame visible during recovery.
	if hurt_animation_finished:
		hold_last_hurt_frame()

	# Remain hurt until hitstun and knockback end.
	if player.isStunned or player.knockback_timer > 0.0:
		return

	if player.is_on_floor():
		return_to_ground()
	else:
		return_to_air()


func Exit() -> void:
	flash_timer = 0.0
	hurt_animation_finished = false

	current_hurt_animation = ""

	is_crouch_hurt = false
	pending_crouch_hit = false

	if crouch_state:
		crouch_state.set_crouching_hurtbox(false)

	reset_flash()

#endregion


#region Hurtbox Management

func update_hurtbox() -> void:
	if crouch_state == null:
		return

	crouch_state.set_crouching_hurtbox(
		is_crouch_hurt
	)


func switch_to_normal_hurt() -> void:
	is_crouch_hurt = false
	hurt_animation_finished = false

	update_hurtbox()
	play_hurt_animation()

#endregion


#region Hurt Animation

func get_hurt_animation() -> String:
	if player.anim == null:
		return hurt_animation

	if player.anim.sprite_frames == null:
		return hurt_animation

	if is_crouch_hurt and use_crouch_hurt_animation:
		if player.anim.sprite_frames.has_animation(
			crouch_hurt_animation
		):
			return crouch_hurt_animation

	return hurt_animation


func play_hurt_animation() -> void:
	if player.anim == null:
		return

	if player.anim.sprite_frames == null:
		return

	current_hurt_animation = get_hurt_animation()

	if not player.anim.sprite_frames.has_animation(
		current_hurt_animation
	):
		return

	player.anim.play(current_hurt_animation)
	player.anim.set_frame_and_progress(0, 0.0)


func hold_last_hurt_frame() -> void:
	if player.anim == null:
		return

	var frames: SpriteFrames = player.anim.sprite_frames

	if frames == null:
		return

	if not frames.has_animation(current_hurt_animation):
		return

	var frame_count: int = frames.get_frame_count(
		current_hurt_animation
	)

	if frame_count <= 0:
		return

	if player.anim.animation != StringName(
		current_hurt_animation
	):
		player.anim.animation = StringName(
			current_hurt_animation
		)

	player.anim.pause()

	player.anim.set_frame_and_progress(
		frame_count - 1,
		0.0
	)

#endregion


#region Hit Flash

func start_hit_flash() -> void:
	if not enable_hit_flash:
		return

	if player.visuals == null:
		return

	flash_timer = flash_duration
	player.visuals.modulate = flash_color


func update_hit_flash(delta: float) -> void:
	if flash_timer <= 0.0:
		return

	flash_timer = maxf(
		flash_timer - delta,
		0.0
	)

	if flash_timer <= 0.0:
		reset_flash()


func reset_flash() -> void:
	if player.visuals:
		player.visuals.modulate = original_modulate

#endregion


#region Repeated Hits

func receive_additional_hit() -> void:
	if player.is_dead:
		return

	# A launcher overrides crouching hitstun.
	if is_crouch_hurt and player.is_launched:
		switch_to_normal_hurt()

	pending_crouch_hit = false

	# Preserve the current hurt animation frame.
	start_hit_flash()

#endregion


#region Animation Signals

func _on_animation_finished() -> void:
	if fsm.current_state != self:
		return

	if player.anim == null:
		return

	if player.anim.animation != StringName(
		current_hurt_animation
	):
		return

	hurt_animation_finished = true
	hold_last_hurt_frame()

#endregion


#region Recovery Transitions

func return_to_ground() -> void:
	# Return directly to crouch when holding down.
	if Input.is_action_pressed(player.crouch_input):
		var restore_crouch_pose: bool = is_crouch_hurt

		transition_to("crouch")

		if restore_crouch_pose:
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


func restore_crouch_animation() -> void:
	if crouch_state == null:
		return

	if fsm.current_state != crouch_state:
		return

	if player.anim == null:
		return

	if player.anim.sprite_frames == null:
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


func return_to_air() -> void:
	player.jump_horizontal_velocity = player.velocity.x

	player.is_jumping = false
	player.is_jump_transitioning = false
	player.jump_transition_finished = true

	transition_to("jump")

#endregion
