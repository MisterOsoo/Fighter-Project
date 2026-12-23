extends Node
class_name MovementVFXComponent


#region References

@export_group("References")

@export var player: BasePlayer
@export var dash_component: DashComponent
@export var air_dash_component: AirDashComponent

#endregion


#region General Settings

@export_group("General Settings")

@export var enabled: bool = true
@export var flip_with_player: bool = true

#endregion


#region Jump VFX

@export_group("Jump VFX")

@export var enable_jump_vfx: bool = true
@export var jump_vfx: PackedScene
@export var jump_marker: Marker2D
@export var jump_offset: Vector2 = Vector2.ZERO

#endregion


#region Landing VFX

@export_group("Landing VFX")

@export var enable_landing_vfx: bool = true
@export var landing_vfx: PackedScene
@export var landing_marker: Marker2D
@export var landing_offset: Vector2 = Vector2.ZERO

#endregion


#region Forward Dash VFX

@export_group("Forward Dash VFX")

@export var enable_forward_dash_vfx: bool = true
@export var forward_dash_vfx: PackedScene
@export var forward_dash_marker: Marker2D
@export var forward_dash_offset: Vector2 = Vector2.ZERO

#endregion


#region Backward Dash VFX

@export_group("Backward Dash VFX")

@export var enable_backward_dash_vfx: bool = true
@export var backward_dash_vfx: PackedScene
@export var backward_dash_marker: Marker2D
@export var backward_dash_offset: Vector2 = Vector2.ZERO

#endregion


#region Forward Air Dash VFX

@export_group("Forward Air Dash VFX")

@export var enable_forward_air_dash_vfx: bool = true
@export var forward_air_dash_vfx: PackedScene
@export var forward_air_dash_marker: Marker2D
@export var forward_air_dash_offset: Vector2 = Vector2.ZERO

#endregion


#region Backward Air Dash VFX

@export_group("Backward Air Dash VFX")

@export var enable_backward_air_dash_vfx: bool = true
@export var backward_air_dash_vfx: PackedScene
@export var backward_air_dash_marker: Marker2D
@export var backward_air_dash_offset: Vector2 = Vector2.ZERO

#endregion


#region Internal Variables

var was_on_floor: bool = false
var floor_initialized: bool = false

var last_grounded_jump_position: Vector2 = Vector2.ZERO

#endregion


#region Initialization

func _ready() -> void:
	if player == null:
		player = get_parent() as BasePlayer

	if player == null:
		push_error(
			"MovementVFXComponent requires a BasePlayer."
		)
		set_physics_process(false)
		return

	process_physics_priority = (
		player.process_physics_priority + 1
	)

	find_components()
	connect_signals()


func find_components() -> void:
	if dash_component == null:
		dash_component = player.dash_component

	if air_dash_component == null:
		air_dash_component = player.air_dash_component

	for child in player.get_children():
		if child is DashComponent:
			if dash_component == null:
				dash_component = child as DashComponent

		if child is AirDashComponent:
			if air_dash_component == null:
				air_dash_component = child as AirDashComponent


func connect_signals() -> void:
	if dash_component:
		if not dash_component.dash_started.is_connected(
			_on_dash_started
		):
			dash_component.dash_started.connect(
				_on_dash_started
			)

	if air_dash_component:
		if not air_dash_component.air_dash_started.is_connected(
			_on_air_dash_started
		):
			air_dash_component.air_dash_started.connect(
				_on_air_dash_started
			)

#endregion


#region Physics

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return

	var on_floor: bool = player.is_on_floor()

	# Remember the exact grounded marker position.
	if on_floor:
		last_grounded_jump_position = get_marker_position(
			jump_marker
		)

	# Prevent effects from spawning on initialization.
	if not floor_initialized:
		was_on_floor = on_floor
		floor_initialized = true
		return

	if enabled and not player.is_dead:

		# Jump.
		if was_on_floor and not on_floor:
			if player.is_jumping and player.velocity.y < 0.0:
				if not player.is_launched:
					spawn_jump_vfx()

		# Landing.
		elif not was_on_floor and on_floor:
			spawn_landing_vfx()

	was_on_floor = on_floor

#endregion


#region Jump and Landing

func spawn_jump_vfx() -> void:
	if not enable_jump_vfx:
		return

	spawn_vfx(
		jump_vfx,
		last_grounded_jump_position,
		jump_offset
	)


func spawn_landing_vfx() -> void:
	if not enable_landing_vfx:
		return

	spawn_vfx(
		landing_vfx,
		get_marker_position(landing_marker),
		landing_offset
	)

#endregion


#region Ground Dash

func _on_dash_started() -> void:
	if not enabled:
		return

	if not is_instance_valid(player):
		return

	if player.is_dead:
		return

	if dash_component.is_forward_dash:
		spawn_forward_dash_vfx()
	else:
		spawn_backward_dash_vfx()


func spawn_forward_dash_vfx() -> void:
	if not enable_forward_dash_vfx:
		return

	spawn_vfx(
		forward_dash_vfx,
		get_marker_position(forward_dash_marker),
		forward_dash_offset
	)


func spawn_backward_dash_vfx() -> void:
	if not enable_backward_dash_vfx:
		return

	spawn_vfx(
		backward_dash_vfx,
		get_marker_position(backward_dash_marker),
		backward_dash_offset
	)

#endregion


#region Air Dash

func _on_air_dash_started() -> void:
	if not enabled:
		return

	if not is_instance_valid(player):
		return

	if player.is_dead:
		return

	var is_forward: bool = (
		air_dash_component.air_dash_direction
		== player.facing_direction
	)

	if is_forward:
		spawn_forward_air_dash_vfx()
	else:
		spawn_backward_air_dash_vfx()


func spawn_forward_air_dash_vfx() -> void:
	if not enable_forward_air_dash_vfx:
		return

	spawn_vfx(
		forward_air_dash_vfx,
		get_marker_position(forward_air_dash_marker),
		forward_air_dash_offset
	)


func spawn_backward_air_dash_vfx() -> void:
	if not enable_backward_air_dash_vfx:
		return

	spawn_vfx(
		backward_air_dash_vfx,
		get_marker_position(backward_air_dash_marker),
		backward_air_dash_offset
	)

#endregion


#region Marker Position

func get_marker_position(
	marker: Marker2D
) -> Vector2:
	if is_instance_valid(marker):
		return marker.global_position

	return player.global_position

#endregion


#region VFX Spawning

func spawn_vfx(
	vfx_scene: PackedScene,
	spawn_position: Vector2,
	spawn_offset: Vector2 = Vector2.ZERO
) -> void:
	if not enabled:
		return

	if vfx_scene == null:
		return

	if not is_instance_valid(player):
		return

	var scene_root: Node = get_tree().current_scene

	if scene_root == null:
		return

	var instance: Node = vfx_scene.instantiate()

	if not instance is Node2D:
		push_warning(
			"MovementVFXComponent: VFX root must inherit Node2D."
		)

		instance.queue_free()
		return

	var effect: Node2D = instance as Node2D

	# Mirror the manual offset when facing left.
	if flip_with_player:
		spawn_offset.x *= player.facing_direction

	# Make the VFX independent of parent transforms.
	effect.top_level = true

	# Set the exact world position.
	effect.position = spawn_position + spawn_offset

	# Preserve the original effect scale.
	if flip_with_player:
		effect.scale.x *= player.facing_direction

	scene_root.add_child(effect)

	# Find the animation responsible for this effect.
	var animated_sprite: AnimatedSprite2D = (
		find_animated_sprite(effect)
	)

	if animated_sprite == null:
		push_warning(
			"MovementVFXComponent: No AnimatedSprite2D found."
		)

		effect.queue_free()
		return

	if animated_sprite.sprite_frames == null:
		push_warning(
			"MovementVFXComponent: Missing SpriteFrames."
		)

		effect.queue_free()
		return

	var frames: SpriteFrames = animated_sprite.sprite_frames
	var animation_name: StringName = animated_sprite.animation

	if not frames.has_animation(animation_name):
		push_warning(
			"MovementVFXComponent: Missing animation."
		)

		effect.queue_free()
		return

	if frames.get_frame_count(animation_name) == 0:
		effect.queue_free()
		return

	# Ensure looping is disabled without modifying
	# the original shared SpriteFrames resource.
	if frames.get_animation_loop(animation_name):
		frames = frames.duplicate() as SpriteFrames

		frames.set_animation_loop(
			animation_name,
			false
		)

		animated_sprite.sprite_frames = frames

	# Destroy the entire effect when its animation ends.
	animated_sprite.animation_finished.connect(
		effect.queue_free,
		CONNECT_ONE_SHOT
	)

	# Start from the first frame.
	animated_sprite.play(animation_name)

	animated_sprite.set_frame_and_progress(
		0,
		0.0
	)

#endregion


#region Animation Detection

func find_animated_sprite(
	node: Node
) -> AnimatedSprite2D:
	if node is AnimatedSprite2D:
		return node as AnimatedSprite2D

	for child in node.get_children():
		var sprite: AnimatedSprite2D = (
			find_animated_sprite(child)
		)

		if sprite != null:
			return sprite

	return null

#endregion
