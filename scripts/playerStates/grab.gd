extends State
class_name GrabState


#region Input Settings

@export_group("Input")

@export var grab_input: StringName = &"grab"

#endregion


#region Grab Settings

@export_group("Grab Settings")

@export var grab_hitbox: GrabHitbox

@export var allow_crouch_grab: bool = true

@export var pause_animation_on_connection: bool = true

#endregion


#region Debug Settings

@export_group("Debug")

@export var debug_grabs: bool = true

@export var simulate_enemy_tech: bool = false

#endregion


#region References

@onready var player: BasePlayer = (
	get_parent().get_parent() as BasePlayer
)

#endregion


#region Internal Variables

var current_target: CharacterBody2D

var grab_active: bool = false
var grab_connected: bool = false
var grab_resolved: bool = false

#endregion


#region Initialization

func _ready() -> void:
	# Check grab inputs before the FSM updates
	# its current grounded state.
	process_physics_priority = (
		get_parent().process_physics_priority - 1
	)

	if grab_hitbox == null:
		push_warning(
			"GrabState: GrabHitbox is not assigned."
		)
		return

	connect_grab_signals()


func connect_grab_signals() -> void:
	if not grab_hitbox.grab_attempted.is_connected(
		_on_grab_attempted
	):
		grab_hitbox.grab_attempted.connect(
			_on_grab_attempted
		)

	if not grab_hitbox.grab_successful.is_connected(
		_on_grab_successful
	):
		grab_hitbox.grab_successful.connect(
			_on_grab_successful
		)

	if not grab_hitbox.grab_teched.is_connected(
		_on_grab_teched
	):
		grab_hitbox.grab_teched.connect(
			_on_grab_teched
		)

	if not grab_hitbox.grab_missed.is_connected(
		_on_grab_missed
	):
		grab_hitbox.grab_missed.connect(
			_on_grab_missed
		)

	if not grab_hitbox.grab_cancelled.is_connected(
		_on_grab_cancelled
	):
		grab_hitbox.grab_cancelled.connect(
			_on_grab_cancelled
		)

#endregion


#region Input Handling

func _physics_process(_delta: float) -> void:
	if player == null or player.fsm == null:
		return

	if grab_active:
		return

	if not InputMap.has_action(grab_input):
		return

	if not Input.is_action_just_pressed(grab_input):
		return

	if not can_grab():
		return

	player.fsm.transition_to("grab")


func can_grab() -> bool:
	if grab_hitbox == null:
		return false

	if not player.can_use_ground_states():
		return false

	if player.anim == null:
		return false

	if player.anim.sprite_frames == null:
		return false

	if grab_hitbox.character != player:
		push_warning(
			"GrabState: Incorrect GrabHitbox character."
		)
		return false

	if grab_hitbox.animated_sprite != player.anim:
		push_warning(
			"GrabState: Incorrect AnimatedSprite2D."
		)
		return false

	if grab_hitbox.collision == null:
		push_warning(
			"GrabState: GrabCollision is missing."
		)
		return false

	var animation_name: StringName = StringName(
		grab_hitbox.grab_animation
	)

	if not player.anim.sprite_frames.has_animation(
		animation_name
	):
		push_warning(
			"GrabState: Grab animation is missing."
		)
		return false

	var current_state: State = player.fsm.current_state

	if current_state == null:
		return false

	match current_state.name.to_lower():
		"idle", "move":
			return true

		"crouch":
			return allow_crouch_grab

	return false

#endregion


#region State Functions

func Enter() -> void:
	if grab_hitbox == null:
		transition_to("idle")
		return

	grab_hitbox.reset_grab()

	grab_active = true
	grab_connected = false
	grab_resolved = false

	current_target = null

	# Prevent movement and other attacks.
	player.isAttacking = true
	player.velocity.x = 0.0
	player.jump_horizontal_velocity = 0.0

	# Always restart the grab attempt animation.
	player.anim.stop()

	player.anim.play(
		StringName(grab_hitbox.grab_animation)
	)

	player.anim.set_frame_and_progress(0, 0.0)

	if debug_grabs:
		print(
			"[GrabState] ",
			player.name,
			" started a grab."
		)


func Update(_delta: float) -> void:
	pass


func PhysicsUpdate(_delta: float) -> void:
	if not grab_active:
		return

	if player.is_dead or player.isStunned:
		return

	player.velocity.x = 0.0

	# Return to normal movement after resolution.
	if grab_resolved:
		finish_grab()
		return

	if not player.is_on_floor():
		grab_hitbox.cancel_grab()
		transition_to("jump")
		return

	# Wait for the defender's tech window.
	if grab_hitbox.waiting_for_tech:
		return

	# Safety check if another animation interrupts us.
	if player.anim.animation != StringName(
		grab_hitbox.grab_animation
	):
		finish_grab()
		return

	# Safety check for an animation that ended
	# without producing a grab result.
	if not player.anim.is_playing():
		finish_grab()


func Exit() -> void:
	grab_active = false

	if grab_hitbox:
		if (
			grab_hitbox.waiting_for_tech
			or (
				grab_hitbox.grab_started
				and not grab_hitbox.grab_resolved
			)
		):
			grab_hitbox.cancel_grab()

		grab_hitbox.reset_grab()

	player.isAttacking = false

	current_target = null
	grab_connected = false
	grab_resolved = false

#endregion


#region Grab Signal Handling

func _on_grab_attempted(
	target: CharacterBody2D
) -> void:
	if not grab_active:
		return

	current_target = target
	grab_connected = true

	if pause_animation_on_connection:
		player.anim.pause()

	if debug_grabs:
		print(
			"[GrabState] Connected with ",
			target.name,
			". Waiting for tech."
		)

	# Temporary testing option until the enemy
	# has its own grab tech behavior.
	if simulate_enemy_tech:
		grab_hitbox.try_tech(target)


func _on_grab_successful(
	target: CharacterBody2D
) -> void:
	if not grab_active:
		return

	current_target = target
	grab_resolved = true

	if debug_grabs:
		print(
			"[GrabState] Successfully grabbed ",
			target.name
		)

	# Future grab execution logic goes here.
	# This is where we will begin the throw,
	# control the target and apply damage.


func _on_grab_teched(
	target: CharacterBody2D
) -> void:
	if not grab_active:
		return

	grab_resolved = true

	if debug_grabs:
		print(
			"[GrabState] ",
			target.name,
			" teched the grab!"
		)

	# Future grab tech animation, separation
	# and special meter rewards go here.


func _on_grab_missed() -> void:
	if not grab_active:
		return

	grab_resolved = true

	if debug_grabs:
		print("[GrabState] Grab missed.")


func _on_grab_cancelled() -> void:
	if not grab_active:
		return

	grab_resolved = true

	if debug_grabs:
		print("[GrabState] Grab cancelled.")

#endregion


#region Grab Completion

func finish_grab() -> void:
	if not grab_active:
		return

	player.isAttacking = false

	if not player.is_on_floor():
		transition_to("jump")
		return

	player.update_ground_state()

#endregion
