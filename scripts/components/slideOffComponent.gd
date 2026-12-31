extends Node
class_name SlideOffComponent


#region Slide Settings

@export_group("Slide Off Settings")

@export var enabled: bool = true

@export var slide_speed: float = 400.0

@export_range(0.01, 0.5, 0.01)
var slide_duration: float = 0.08

@export_range(0.0, 1.0, 0.05)
var minimum_normal_y: float = 0.45

@export_range(0.0, 1.0, 0.01)
var center_threshold: float = 0.10

#endregion


#region Group Settings

@export_group("Fighter Groups")

@export var player_group: StringName = &"player"
@export var enemy_group: StringName = &"enemy"

#endregion


#region Debug Settings

@export_group("Debug")

@export var debug_prints: bool = false

#endregion


#region References

@onready var fighter: CharacterBody2D = (
	get_parent() as CharacterBody2D
)

#endregion


#region Internal Variables

var is_sliding: bool = false
var slide_direction: int = 0
var slide_timer: float = 0.0

var previous_horizontal_velocity: float = 0.0

#endregion


#region Initialization

func _ready() -> void:
	if fighter == null:
		push_warning(
			"SlideOffComponent requires a CharacterBody2D parent."
		)
		set_physics_process(false)
		return

	# Check collisions after the fighter has moved.
	process_physics_priority = (
		fighter.process_physics_priority + 1
	)

#endregion


#region Physics

func _physics_process(delta: float) -> void:
	if not enabled:
		stop_slide()
		return

	if not is_sliding:
		check_fighter_collisions()

	if is_sliding:
		apply_slide(delta)

	previous_horizontal_velocity = fighter.velocity.x

#endregion


#region Collision Detection

func check_fighter_collisions() -> void:
	for i in range(fighter.get_slide_collision_count()):
		var collision: KinematicCollision2D = (
			fighter.get_slide_collision(i)
		)

		var other_fighter: CharacterBody2D = (
			collision.get_collider() as CharacterBody2D
		)

		if other_fighter == null:
			continue

		if not is_valid_fighter(other_fighter):
			continue

		var normal: Vector2 = collision.get_normal()

		# Only activate when landing on top of a fighter.
		if normal.y > -minimum_normal_y:
			continue

		var direction: int = get_slide_direction(normal)

		start_slide(direction)
		return


func is_valid_fighter(
	other_fighter: CharacterBody2D
) -> bool:
	if other_fighter == fighter:
		return false

	return (
		other_fighter.is_in_group(player_group)
		or other_fighter.is_in_group(enemy_group)
	)

#endregion


#region Slide Direction

func get_slide_direction(normal: Vector2) -> int:
	# Landed toward the right side.
	if normal.x > center_threshold:
		return 1

	# Landed toward the left side.
	if normal.x < -center_threshold:
		return -1

	# Landed near the exact center.
	# Preserve existing horizontal momentum.
	if previous_horizontal_velocity > 1.0:
		return 1

	if previous_horizontal_velocity < -1.0:
		return -1

	# No momentum. Slide backward.
	if "facing_direction" in fighter:
		var facing: int = int(
			fighter.get("facing_direction")
		)

		return -1 if facing >= 0 else 1

	# Fallback direction.
	return -1 if fighter.is_in_group(player_group) else 1

#endregion


#region Slide Logic

func start_slide(direction: int) -> void:
	if is_sliding:
		return

	is_sliding = true
	slide_direction = direction
	slide_timer = slide_duration

	if debug_prints:
		print(
			"[",
			fighter.name,
			"] Sliding off fighter. Direction: ",
			slide_direction
		)


func apply_slide(delta: float) -> void:
	var movement: Vector2 = Vector2(
		slide_direction * slide_speed * minf(delta, slide_timer),
		0.0
	)

	# Move independently of normal movement velocity.
	var collision: KinematicCollision2D = (
		fighter.move_and_collide(movement)
	)

	# Reverse direction if a wall blocks the slide.
	if collision:
		var normal: Vector2 = collision.get_normal()

		if absf(normal.x) > 0.8:
			slide_direction *= -1

	slide_timer -= delta

	if slide_timer <= 0.0:
		stop_slide()


func stop_slide() -> void:
	is_sliding = false
	slide_direction = 0
	slide_timer = 0.0

#endregion
