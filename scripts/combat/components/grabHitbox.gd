@tool
extends Area2D
class_name GrabHitbox


#region Signals

signal grab_attempted(target: CharacterBody2D)
signal grab_successful(target: CharacterBody2D)
signal grab_teched(target: CharacterBody2D)
signal grab_missed
signal grab_cancelled
signal grab_window_started
signal grab_window_ended

#endregion


#region Collision Shape Settings

enum ShapeType {
	RECTANGLE,
	CIRCLE,
	CAPSULE
}

@export_group("Collision Shape")

@export var shape_type: ShapeType = ShapeType.RECTANGLE

@export_tool_button("Add Collision Shape")
var add_collision_shape_button: Callable = add_collision_shape

#endregion


#region References

@export_group("References")

@export var character: CharacterBody2D

@export var animated_sprite: AnimatedSprite2D:
	set(value):
		animated_sprite = value
		notify_property_list_changed()

#endregion


#region Animation Settings

@export_group("Grab Animation")

@export_custom(PROPERTY_HINT_ENUM, "")
var grab_animation: String = "grabAttempt"

@export var active_frames: Array[int] = [2, 3, 4]

#endregion


#region Grab Restrictions

@export_group("Grab Restrictions")

@export var can_grab_grounded: bool = true
@export var can_grab_airborne: bool = false

@export var can_grab_blocking: bool = true
@export var can_grab_hitstun: bool = false
@export var can_grab_blockstun: bool = false

@export var can_grab_guard_broken: bool = true

#endregion


#region Grab Tech Settings

@export_group("Grab Tech")

@export var can_be_teched: bool = true

@export_range(1, 60, 1)
var tech_window_frames: int = 8

#endregion


#region Debug Settings

@export_group("Debug")

@export var debug_grabs: bool = true

#endregion


#region Internal Variables

var collision: CollisionShape2D

var grab_target: CharacterBody2D

var is_active: bool = false
var grab_started: bool = false
var grab_connected: bool = false
var waiting_for_tech: bool = false
var grab_resolved: bool = false

var tech_frames_remaining: int = 0

#endregion


#region Inspector Animation Dropdown

func _validate_property(property: Dictionary) -> void:
	if property.name == "grab_animation":
		if animated_sprite and animated_sprite.sprite_frames:
			var animations: PackedStringArray = (
				animated_sprite.sprite_frames.get_animation_names()
			)

			property.hint = PROPERTY_HINT_ENUM
			property.hint_string = ",".join(animations)

#endregion


#region Initialization

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	collision = get_node_or_null(
		"GrabCollision"
	) as CollisionShape2D

	if collision == null:
		push_warning(
			"GrabHitbox: Missing GrabCollision."
		)

		set_physics_process(false)
		return

	collision.set_deferred("disabled", true)

	if character == null:
		push_warning(
			"GrabHitbox: Character not assigned."
		)
		return

	if animated_sprite == null:
		push_warning(
			"GrabHitbox: AnimatedSprite2D not assigned."
		)
		return

	monitoring = true

	connect_signals()
	update_grab_hitbox()


func connect_signals() -> void:
	if not area_entered.is_connected(
		_on_area_entered
	):
		area_entered.connect(
			_on_area_entered
		)

	if not animated_sprite.frame_changed.is_connected(
		update_grab_hitbox
	):
		animated_sprite.frame_changed.connect(
			update_grab_hitbox
		)

	if not animated_sprite.animation_changed.is_connected(
		update_grab_hitbox
	):
		animated_sprite.animation_changed.connect(
			update_grab_hitbox
		)

	if not animated_sprite.animation_finished.is_connected(
		_on_animation_finished
	):
		animated_sprite.animation_finished.connect(
			_on_animation_finished
		)

#endregion


#region Physics

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if not is_instance_valid(character):
		if waiting_for_tech:
			cancel_grab()

		return

	if not is_instance_valid(animated_sprite):
		if waiting_for_tech:
			cancel_grab()

		return

	# Update active frames even if the same
	# animation is restarted.
	if not waiting_for_tech:
		update_grab_hitbox()

	# Check currently overlapping hurtboxes.
	if is_active and not grab_connected:
		check_overlapping_hurtboxes()

	# Process the tech window.
	if waiting_for_tech:
		update_tech_window()

#endregion


#region Active Frame Handling

func update_grab_hitbox() -> void:
	if Engine.is_editor_hint():
		return

	if collision == null:
		return

	if not is_instance_valid(animated_sprite):
		return

	# A connected grab remains pending even
	# if the attempt animation is paused.
	if waiting_for_tech:
		set_hitbox_active(false)
		return

	var correct_animation: bool = (
		animated_sprite.animation == grab_animation
	)

	if not correct_animation:
		if grab_started:
			reset_grab()

		return

	if not animated_sprite.is_playing():
		set_hitbox_active(false)
		return

	# Start a new grab attempt.
	if not grab_started:
		grab_started = true
		grab_connected = false
		grab_resolved = false
		grab_target = null

	if grab_connected or grab_resolved:
		set_hitbox_active(false)
		return

	# Only activate during selected frames.
	var active: bool = (
		animated_sprite.frame in active_frames
	)

	set_hitbox_active(active)


func set_hitbox_active(value: bool) -> void:
	if is_active == value:
		return

	is_active = value

	if collision:
		collision.set_deferred(
			"disabled",
			not value
		)

	if is_active:
		grab_window_started.emit()

		if debug_grabs:
			print(
				"[GrabHitbox] Active frame: ",
				animated_sprite.frame
			)
	else:
		grab_window_ended.emit()

#endregion


#region Grab Detection

func _on_area_entered(area: Area2D) -> void:
	if Engine.is_editor_hint():
		return

	try_grab_area(area)


func check_overlapping_hurtboxes() -> void:
	if not is_active:
		return

	for area in get_overlapping_areas():
		if grab_connected:
			return

		try_grab_area(area)


func try_grab_area(area: Area2D) -> void:
	if not is_active:
		return

	if grab_connected or waiting_for_tech or grab_resolved:
		return

	if not area is Hurtbox:
		return

	var hurtbox: Hurtbox = area as Hurtbox

	if not is_instance_valid(hurtbox.character):
		return

	var target: CharacterBody2D = hurtbox.character

	if not can_grab_target(target):
		return

	begin_grab_attempt(target)

#endregion


#region Grab Eligibility

func can_grab_target(
	target: CharacterBody2D
) -> bool:
	if not is_instance_valid(character):
		return false

	if not is_instance_valid(target):
		return false

	# Cannot grab yourself.
	if target == character:
		return false

	# Prevent friendly grabs.
	if character.is_in_group("player"):
		if not target.is_in_group("enemy"):
			return false

	elif character.is_in_group("enemy"):
		if not target.is_in_group("player"):
			return false

	# Attacker restrictions.
	if character.get("is_dead") == true:
		return false

	if character.get("isStunned") == true:
		return false

	# Target restrictions.
	if target.get("is_dead") == true:
		return false

	if target.get("death_pending") == true:
		return false

	if target.get("is_grabbed") == true:
		return false

	# Ground and air restrictions.
	if target.is_on_floor():
		if not can_grab_grounded:
			return false
	else:
		if not can_grab_airborne:
			return false

	# Blocking restrictions.
	var block_component: BlockComponent = (
		target.get("block_component") as BlockComponent
	)

	var guard_broken: bool = false

	if block_component:
		guard_broken = block_component.is_guard_broken

		if guard_broken:
			if not can_grab_guard_broken:
				return false

		if block_component.is_blocking:
			if not can_grab_blocking:
				return false

		if block_component.blockstun_timer > 0.0:
			if not can_grab_blockstun:
				return false

	# Guard break has its own grab restriction.
	if not guard_broken:
		if target.get("isStunned") == true:
			if not can_grab_hitstun:
				return false

	return true

#endregion


#region Grab Attempt

func begin_grab_attempt(
	target: CharacterBody2D
) -> void:
	if grab_connected or waiting_for_tech or grab_resolved:
		return

	grab_target = target
	grab_connected = true

	set_hitbox_active(false)

	if can_be_teched:
		waiting_for_tech = true

		# Allow the configured number of complete
		# physics ticks after contact.
		tech_frames_remaining = tech_window_frames + 1

	if debug_grabs:
		print(
			"[GrabHitbox] ",
			character.name,
			" attempted to grab ",
			target.name
		)

	grab_attempted.emit(target)

	# A signal listener may have resolved or
	# cancelled the grab immediately.
	if grab_resolved or not grab_connected:
		return

	if not can_be_teched:
		confirm_grab()
		return

	if debug_grabs:
		print(
			"[GrabHitbox] Tech window opened: ",
			tech_window_frames,
			" frames."
		)

#endregion


#region Grab Tech

func update_tech_window() -> void:
	if not waiting_for_tech:
		return

	if not is_instance_valid(grab_target):
		cancel_grab()
		return

	if not is_instance_valid(character):
		cancel_grab()
		return

	# Cancel if the attacker is interrupted.
	if (
		character.get("is_dead") == true
		or character.get("isStunned") == true
		or character.get("death_pending") == true
	):
		cancel_grab()
		return

	# Cancel if the defender dies.
	if (
		grab_target.get("is_dead") == true
		or grab_target.get("death_pending") == true
	):
		cancel_grab()
		return

	tech_frames_remaining -= 1

	if tech_frames_remaining <= 0:
		confirm_grab()


func try_tech(
	defender: CharacterBody2D
) -> bool:
	if not can_be_teched:
		return false

	if not waiting_for_tech:
		return false

	if grab_resolved:
		return false

	if not is_instance_valid(grab_target):
		return false

	if defender != grab_target:
		return false

	if tech_frames_remaining <= 0:
		return false

	waiting_for_tech = false
	grab_resolved = true
	tech_frames_remaining = 0

	set_hitbox_active(false)

	var target: CharacterBody2D = grab_target

	if debug_grabs:
		print(
			"[GrabHitbox] ",
			target.name,
			" successfully teched the grab!"
		)

	grab_teched.emit(target)

	return true

#endregion


#region Grab Success

func confirm_grab() -> void:
	if grab_resolved or not grab_connected:
		return

	if not is_instance_valid(grab_target):
		cancel_grab()
		return

	waiting_for_tech = false
	grab_resolved = true
	tech_frames_remaining = 0

	set_hitbox_active(false)

	var target: CharacterBody2D = grab_target

	if debug_grabs:
		print(
			"[GrabHitbox] ",
			character.name,
			" successfully grabbed ",
			target.name
		)

	grab_successful.emit(target)

#endregion


#region Grab Cancellation

func cancel_grab() -> void:
	if not grab_started and not waiting_for_tech:
		return

	waiting_for_tech = false
	grab_connected = false
	grab_resolved = true

	tech_frames_remaining = 0
	grab_target = null

	set_hitbox_active(false)

	if debug_grabs:
		print("[GrabHitbox] Grab cancelled.")

	grab_cancelled.emit()

#endregion


#region Animation Finished

func _on_animation_finished() -> void:
	if not is_instance_valid(animated_sprite):
		return

	if animated_sprite.animation != grab_animation:
		return

	set_hitbox_active(false)

	# The tech window is independent of whether
	# the grab attempt animation has finished.
	if waiting_for_tech:
		return

	var missed: bool = (
		grab_started
		and not grab_connected
		and not grab_resolved
	)

	reset_grab()

	if missed:
		if debug_grabs:
			print(
				"[GrabHitbox] Grab missed."
			)

		grab_missed.emit()

#endregion


#region Reset

func reset_grab() -> void:
	set_hitbox_active(false)

	grab_target = null

	grab_started = false
	grab_connected = false
	waiting_for_tech = false
	grab_resolved = false

	tech_frames_remaining = 0

#endregion


#region Collision Shape Generation

func add_collision_shape() -> void:
	if not Engine.is_editor_hint():
		return

	call_deferred("_create_collision_shape")


func _create_collision_shape() -> void:
	if not is_inside_tree():
		return

	var existing_collision: CollisionShape2D = (
		get_node_or_null("GrabCollision") as CollisionShape2D
	)

	if existing_collision:
		push_warning(
			"GrabHitbox: GrabCollision already exists."
		)
		return

	var new_collision := CollisionShape2D.new()

	new_collision.name = "GrabCollision"

	match shape_type:

		ShapeType.RECTANGLE:
			new_collision.shape = RectangleShape2D.new()

		ShapeType.CIRCLE:
			new_collision.shape = CircleShape2D.new()

		ShapeType.CAPSULE:
			new_collision.shape = CapsuleShape2D.new()

	# Transparent purple.
	new_collision.debug_color = Color(
		0.65,
		0.15,
		1.0,
		0.4
	)

	add_child(new_collision)

	var scene_root: Node = get_tree().edited_scene_root

	if scene_root:
		new_collision.owner = scene_root

	notify_property_list_changed()

#endregion
