extends State
class_name AttackState


#region Attack Settings

@export_group("Ground Attacks")

@export var light_attack: AttackData
@export var heavy_attack: AttackData

@export_group("Crouching Attacks")

@export var crouch_light_attack: AttackData
@export var crouch_heavy_attack: AttackData

@export_group("Air Attacks")

@export var air_light_attack: AttackData
@export var air_heavy_attack: AttackData

#endregion


#region Input Settings

@export_group("Input")

@export var light_input: StringName = &"lightAtk"
@export var heavy_input: StringName = &"heavyAtk"
@export var jump_input: StringName = &"ui_accept"

#endregion


#region Combo Settings

@export_group("Combo")

@export_range(0, 20, 1)
var input_buffer_frames: int = 4

#endregion


#region Jump Cancel Settings

@export_group("Jump Cancel")

@export var hold_jump_buffer_until_cancel: bool = true

@export_range(0, 60, 1)
var jump_buffer_frames: int = 5

#endregion


#region Landing Cancel Settings

@export_group("Landing Cancel")

@export var enable_landing_cancel: bool = true

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

#endregion


#region Internal Variables

var current_attack: AttackData
var requested_attack: AttackData

var hit_confirmed: bool = false

var buffered_input: StringName = &""
var buffer_frames_remaining: int = 0

var jump_buffered: bool = false
var jump_buffer_remaining: int = 0

var attack_finished: bool = false
var attack_started: bool = false
var attack_started_airborne: bool = false

var crouch_attack_active: bool = false

#endregion


#region Initialization

func _ready() -> void:
	if player == null:
		return

	if player.anim:
		if not player.anim.animation_finished.is_connected(
			_on_animation_finished
		):
			player.anim.animation_finished.connect(
				_on_animation_finished
			)

	connect_hitbox_signals()

#endregion


#region Hitbox Connections

func connect_hitbox_signals() -> void:
	if player == null:
		return

	for node in player.find_children(
		"*",
		"activeFrameHitbox",
		true,
		false
	):
		var hitbox: activeFrameHitbox = (
			node as activeFrameHitbox
		)

		if hitbox == null:
			continue

		if not hitbox.hit_confirmed.is_connected(
			notify_hit_confirmed
		):
			hitbox.hit_confirmed.connect(
				notify_hit_confirmed
			)

#endregion


#region Attack Requests

func request_attack(attack_type: StringName) -> void:
	if player == null:
		return

	var airborne: bool = not player.is_on_floor()

	var crouching: bool = (
		not airborne
		and Input.is_action_pressed(player.crouch_input)
	)

	match attack_type:

		&"light":
			if airborne:
				requested_attack = air_light_attack

			elif crouching:
				requested_attack = crouch_light_attack

			else:
				requested_attack = light_attack

		&"heavy":
			if airborne:
				requested_attack = air_heavy_attack

			elif crouching:
				requested_attack = crouch_heavy_attack

			else:
				requested_attack = heavy_attack

		&"crouch_light":
			requested_attack = (
				crouch_light_attack
				if not airborne
				else null
			)

		&"crouch_heavy":
			requested_attack = (
				crouch_heavy_attack
				if not airborne
				else null
			)

		_:
			requested_attack = null

#endregion


#region State Functions

func Enter() -> void:
	if requested_attack == null:
		return_to_movement()
		return

	if player.is_dead or player.isStunned:
		requested_attack = null
		return_to_movement()
		return

	if not is_attack_allowed(requested_attack):
		requested_attack = null
		return_to_movement()
		return

	start_attack(requested_attack)
	requested_attack = null


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if current_attack == null:
		return

	if player.is_dead or player.isStunned:
		return

	if try_landing_cancel():
		return

	# Jump cancel input.
	if current_attack.jump_cancelable:
		if InputMap.has_action(jump_input):
			if Input.is_action_just_pressed(jump_input):
				jump_buffered = true
				jump_buffer_remaining = jump_buffer_frames + 1

	# Light attack buffer.
	if InputMap.has_action(light_input):
		if Input.is_action_just_pressed(light_input):
			buffer_input(&"light")

	# Heavy attack buffer.
	if InputMap.has_action(heavy_input):
		if Input.is_action_just_pressed(heavy_input):
			buffer_input(&"heavy")

	if try_jump_cancel():
		return

	if try_combo_cancel():
		return

	# Update jump buffer.
	if jump_buffered and not hold_jump_buffer_until_cancel:
		jump_buffer_remaining -= 1

		if jump_buffer_remaining <= 0:
			jump_buffered = false
			jump_buffer_remaining = 0

	# Update attack buffer.
	if buffer_frames_remaining > 0:
		buffer_frames_remaining -= 1

		if buffer_frames_remaining <= 0:
			buffered_input = &""

	if attack_finished:
		return_to_movement()


func Exit() -> void:
	clear_hitbox_bounce_settings()
	restore_crouching_hurtbox()

	current_attack = null
	requested_attack = null

	hit_confirmed = false

	buffered_input = &""
	buffer_frames_remaining = 0

	jump_buffered = false
	jump_buffer_remaining = 0

	attack_finished = false
	attack_started = false
	attack_started_airborne = false

	player.isAttacking = false

#endregion


#region Attack Handling

func start_attack(attack: AttackData) -> void:
	if attack == null:
		return

	current_attack = attack

	hit_confirmed = false

	buffered_input = &""
	buffer_frames_remaining = 0

	jump_buffered = false
	jump_buffer_remaining = 0

	attack_finished = false
	attack_started = true

	attack_started_airborne = (
		attack.air_only or not player.is_on_floor()
	)

	player.isAttacking = true

	update_crouching_hurtbox(attack)
	apply_hitbox_bounce_settings(attack)

	if attack.lock_horizontal_movement:
		player.velocity.x = 0.0

	if player.anim == null:
		attack_finished = true
		return

	if player.anim.sprite_frames == null:
		attack_finished = true
		return

	if not player.anim.sprite_frames.has_animation(
		attack.animation_name
	):
		push_warning(
			"Missing attack animation: " +
			str(attack.animation_name)
		)

		attack_finished = true
		return

	player.anim.play(attack.animation_name)
	player.anim.set_frame_and_progress(0, 0.0)


func is_attack_allowed(attack: AttackData) -> bool:
	if attack == null:
		return false

	if attack.ground_only and not player.is_on_floor():
		return false

	if attack.air_only and player.is_on_floor():
		return false

	return true

#endregion


#region Crouching Hurtbox

func get_crouch_state() -> CrouchState:
	if player == null or player.fsm == null:
		return null

	for child in player.fsm.get_children():
		if child is CrouchState:
			return child as CrouchState

	return null


func is_crouching_attack(attack: AttackData) -> bool:
	if attack == null:
		return false

	return (
		attack == crouch_light_attack
		or attack == crouch_heavy_attack
	)


func update_crouching_hurtbox(attack: AttackData) -> void:
	var crouch_state: CrouchState = get_crouch_state()

	if crouch_state == null:
		return

	# Both crouching attacks use the crouching hurtbox.
	crouch_attack_active = is_crouching_attack(attack)

	crouch_state.set_crouching_hurtbox(
		crouch_attack_active
	)


func restore_crouching_hurtbox() -> void:
	if not crouch_attack_active:
		return

	crouch_attack_active = false

	var crouch_state: CrouchState = get_crouch_state()

	if crouch_state == null:
		return

	var should_crouch: bool = (
		player.is_on_floor()
		and not player.isStunned
		and not player.is_dead
		and Input.is_action_pressed(player.crouch_input)
	)

	crouch_state.set_crouching_hurtbox(
		should_crouch
	)

#endregion


#region Ground Bounce Hitbox Settings

func apply_hitbox_bounce_settings(attack: AttackData) -> void:
	if player == null:
		return

	for node in player.find_children(
		"*",
		"activeFrameHitbox",
		true,
		false
	):
		var hitbox: activeFrameHitbox = (
			node as activeFrameHitbox
		)

		if hitbox == null:
			continue

		if hitbox.attack_animation == str(
			attack.animation_name
		):
			hitbox.enable_ground_bounce = (
				attack.enable_ground_bounce
			)

			hitbox.bounce_speed = attack.bounce_speed
			hitbox.bounce_hitstun = attack.bounce_hitstun

		else:
			hitbox.enable_ground_bounce = false


func clear_hitbox_bounce_settings() -> void:
	if player == null:
		return

	for node in player.find_children(
		"*",
		"activeFrameHitbox",
		true,
		false
	):
		var hitbox: activeFrameHitbox = (
			node as activeFrameHitbox
		)

		if hitbox:
			hitbox.enable_ground_bounce = false

#endregion


#region Landing Cancel

func try_landing_cancel() -> bool:
	if not enable_landing_cancel:
		return false

	if current_attack == null:
		return false

	if not attack_started_airborne:
		return false

	if not player.is_on_floor():
		return false

	if player.anim:
		player.anim.stop()

	attack_finished = true
	player.isAttacking = false

	return_to_movement()
	return true

#endregion


#region Hit Confirmation

func notify_hit_confirmed(
	attack_animation: StringName
) -> void:
	if current_attack == null:
		return

	if player == null or player.anim == null:
		return

	if player.anim.animation != current_attack.animation_name:
		return

	if attack_animation != current_attack.animation_name:
		return

	hit_confirmed = true

	if jump_buffered:
		try_jump_cancel()

#endregion


#region Input Buffer

func buffer_input(attack_type: StringName) -> void:
	buffered_input = attack_type
	buffer_frames_remaining = input_buffer_frames + 1

#endregion


#region Jump Cancel

func try_jump_cancel() -> bool:
	if current_attack == null:
		return false

	if not current_attack.jump_cancelable:
		return false

	if not jump_buffered:
		return false

	if not player.is_on_floor():
		return false

	if not is_inside_cancel_window():
		return false

	if current_attack.require_hit_to_cancel:
		if not hit_confirmed:
			return false

	var direction: float = Input.get_axis(
		"ui_left",
		"ui_right"
	)

	jump_buffered = false
	jump_buffer_remaining = 0

	player.start_jump(direction)
	player.isAttacking = false

	transition_to("jump")
	return true

#endregion


#region Combo Cancel

func try_combo_cancel() -> bool:
	if current_attack == null:
		return false

	if buffered_input == &"":
		return false

	if buffer_frames_remaining <= 0:
		return false

	if not is_inside_cancel_window():
		return false

	if current_attack.require_hit_to_cancel:
		if not hit_confirmed:
			return false

	var next_attack: AttackData

	match buffered_input:

		&"light":
			next_attack = current_attack.next_light_attack

		&"heavy":
			next_attack = current_attack.next_heavy_attack

		_:
			return false

	if next_attack == null:
		return false

	if not is_attack_allowed(next_attack):
		return false

	start_attack(next_attack)
	return true

#endregion


#region Cancel Window

func is_inside_cancel_window() -> bool:
	if current_attack == null:
		return false

	if player.anim == null:
		return false

	if player.anim.animation != current_attack.animation_name:
		return false

	var current_frame: int = player.anim.frame

	if current_frame < current_attack.cancel_start_frame:
		return false

	if current_frame > current_attack.cancel_end_frame:
		return false

	return true

#endregion


#region Animation Signals

func _on_animation_finished() -> void:
	if current_attack == null:
		return

	if player.anim == null:
		return

	if player.anim.animation != current_attack.animation_name:
		return

	attack_finished = true

#endregion


#region Movement Transitions

func return_to_movement() -> void:
	if player.is_dead or player.isStunned:
		return

	if not player.is_on_floor():
		player.jump_horizontal_velocity = player.velocity.x
		transition_to("jump")
		return

	if Input.is_action_pressed(player.crouch_input):
		transition_to("crouch")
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
