extends Node
class_name GroupCameraController


#region Camera Settings

@export_group("Camera Settings")

@export var phantom_camera: PhantomCamera2D
@export var camera: Camera2D

@export_range(-500.0, 500.0, 0.1)
var y_offset: float = 7.0

#endregion


#region Group Settings

@export_group("Follow Groups")

@export var player_group: StringName = &"player"
@export var enemy_group: StringName = &"enemy"

#endregion


#region Internal Variables

var current_player: Node2D
var current_enemy: Node2D

var update_queued: bool = false

var combat_effects: Node

#endregion


#region Initialization

func _ready() -> void:
	# Process after normal camera updates.
	process_priority = 100

	if phantom_camera == null:
		phantom_camera = get_parent() as PhantomCamera2D

	if phantom_camera == null:
		push_warning(
			"GroupCameraController: PhantomCamera2D not assigned."
		)
		set_process(false)
		return

	if camera == null:
		camera = get_viewport().get_camera_2d()

	combat_effects = get_node_or_null(
		"/root/CombatEffects"
	)

	# Prevent the two offsets from stacking.
	var follow_offset: Vector2 = (
		phantom_camera.follow_offset
	)

	follow_offset.y = 0.0
	phantom_camera.follow_offset = follow_offset

	update_camera_targets()

	# Detect creatures entering or leaving the scene.
	if not get_tree().node_added.is_connected(
		_on_node_added
	):
		get_tree().node_added.connect(
			_on_node_added
		)

	if not get_tree().node_removed.is_connected(
		_on_node_removed
	):
		get_tree().node_removed.connect(
			_on_node_removed
		)

#endregion


#region Camera Processing

func _process(_delta: float) -> void:
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_2d()

	if camera == null:
		return

	update_camera_offset()

#endregion


#region Camera Offset

func update_camera_offset() -> void:
	var shake_y: float = 0.0

	# Preserve the existing CombatEffects screen shake.
	if is_instance_valid(combat_effects):
		var shake_camera: Camera2D = (
			combat_effects.get("shake_camera") as Camera2D
		)

		if shake_camera == camera:
			var shake_offset: Vector2 = (
				combat_effects.get("shake_offset")
			)

			shake_y = shake_offset.y

	# Maintain the vertical offset.
	var target_offset: float = y_offset + shake_y

	if not is_equal_approx(
		camera.offset.y,
		target_offset
	):
		camera.offset.y = target_offset

#endregion


#region Camera Targets

func update_camera_targets() -> void:
	update_queued = false

	if not is_instance_valid(phantom_camera):
		return

	var player_node: Node = get_tree().get_first_node_in_group(
		player_group
	)

	var enemy_node: Node = get_tree().get_first_node_in_group(
		enemy_group
	)

	current_player = player_node as Node2D
	current_enemy = enemy_node as Node2D

	var targets: Array[Node2D] = []

	if is_instance_valid(current_player):
		targets.append(current_player)

	if is_instance_valid(current_enemy):
		if current_enemy != current_player:
			targets.append(current_enemy)

	phantom_camera.follow_targets = targets

#endregion


#region Target Refresh

func queue_target_refresh() -> void:
	if update_queued:
		return

	update_queued = true

	call_deferred("update_camera_targets")


func _on_node_added(_node: Node) -> void:
	queue_target_refresh()


func _on_node_removed(node: Node) -> void:
	if is_instance_valid(current_player):
		if node == current_player or node.is_ancestor_of(
			current_player
		):
			queue_target_refresh()
			return

	if is_instance_valid(current_enemy):
		if node == current_enemy or node.is_ancestor_of(
			current_enemy
		):
			queue_target_refresh()
			return

	if node.is_in_group(player_group):
		queue_target_refresh()
		return

	if node.is_in_group(enemy_group):
		queue_target_refresh()

#endregion


#region Cleanup

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(
		_on_node_added
	):
		get_tree().node_added.disconnect(
			_on_node_added
		)

	if get_tree().node_removed.is_connected(
		_on_node_removed
	):
		get_tree().node_removed.disconnect(
			_on_node_removed
		)

#endregion
