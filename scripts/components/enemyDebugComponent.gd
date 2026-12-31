extends Node
class_name EnemyDebugComponent


#region Debug Settings

@export_group("Debug Settings")

@export var debug_enabled: bool = true

@export var start_paused: bool = false

@export var pause_input: StringName = &"pauseEnemy"

@export var debug_prints: bool = true

#endregion


#region References

@export_group("References")

@export var enemy: BaseEnemy
@export var ai_controller: Node

#endregion


#region Internal Variables

var enemy_paused: bool = false

var original_process_mode: ProcessMode = (
	Node.PROCESS_MODE_INHERIT
)

#endregion


#region Initialization

func _ready() -> void:
	if enemy == null:
		enemy = get_parent() as BaseEnemy

	if enemy == null:
		push_warning(
			"EnemyDebugComponent: BaseEnemy is missing."
		)
		set_physics_process(false)
		return

	if ai_controller == null:
		ai_controller = enemy.get_node_or_null(
			"AIController"
		)

	if ai_controller == null:
		push_warning(
			"EnemyDebugComponent: AIController is missing."
		)
		set_physics_process(false)
		return

	original_process_mode = ai_controller.process_mode

	# Handle debug inputs before normal AI decisions.
	process_physics_priority = -100

	if not InputMap.has_action(pause_input):
		push_warning(
			"EnemyDebugComponent: Missing input action: "
			+ String(pause_input)
		)

	if debug_enabled and start_paused:
		call_deferred("pause_enemy")

#endregion


#region Physics

func _physics_process(_delta: float) -> void:
	if not debug_enabled:
		if enemy_paused:
			resume_enemy()

		return

	if not is_instance_valid(enemy):
		return

	if not is_instance_valid(ai_controller):
		return

	if InputMap.has_action(pause_input):
		if Input.is_action_just_pressed(pause_input):
			toggle_enemy_pause()

	if enemy_paused:
		maintain_paused_state()

#endregion


#region Pause Controller

func toggle_enemy_pause() -> void:
	if enemy_paused:
		resume_enemy()
	else:
		pause_enemy()


func pause_enemy() -> void:
	if enemy_paused:
		return

	if not is_instance_valid(enemy):
		return

	if not is_instance_valid(ai_controller):
		return

	enemy_paused = true

	# Disable the AI and its inheriting children.
	original_process_mode = ai_controller.process_mode

	ai_controller.process_mode = (
		Node.PROCESS_MODE_DISABLED
	)

	maintain_paused_state()

	if debug_prints:
		print(
			"[EnemyDebugComponent] ",
			enemy.name,
			" AI PAUSED"
		)


func resume_enemy() -> void:
	if not enemy_paused:
		return

	enemy_paused = false

	if is_instance_valid(ai_controller):
		ai_controller.process_mode = original_process_mode

	if debug_prints and is_instance_valid(enemy):
		print(
			"[EnemyDebugComponent] ",
			enemy.name,
			" AI RESUMED"
		)

#endregion


#region Pause Behavior

func maintain_paused_state() -> void:
	if enemy.is_dead or enemy.death_pending:
		return

	# Remove movement requests without
	# interfering with combat knockback.
	enemy.movement_direction = 0.0

	# Prevent new AI block requests.
	if enemy.block_component:
		enemy.block_component.clear_ai_block()

	# Preserve combat reactions.
	if enemy.isStunned:
		return

	if enemy.is_launched:
		return

	if enemy.knockback_timer > 0.0:
		return

	if enemy.block_component:
		if enemy.block_component.is_guard_broken:
			return

	if enemy.fsm == null:
		return

	if enemy.fsm.current_state == null:
		return

	var state_name: String = (
		enemy.fsm.current_state.name.to_lower()
	)

	match state_name:
		"move", "jump", "dash", "airdash", \
		"attack", "specialattack":
			cancel_current_action()

		"idle":
			enemy.velocity.x = 0.0

		_:
			# Allow other states to finish naturally.
			# This includes hurt, death, guard break,
			# block recovery and future grabbed states.
			pass


func cancel_current_action() -> void:
	enemy.velocity.x = 0.0
	enemy.movement_direction = 0.0

	# Let the previous state's Exit function
	# clean up its attack or movement variables.
	enemy.fsm.transition_to("idle", true)

#endregion


#region Public Functions

func is_enemy_paused() -> bool:
	return enemy_paused

#endregion


#region Cleanup

func _exit_tree() -> void:
	if enemy_paused and is_instance_valid(ai_controller):
		ai_controller.process_mode = original_process_mode

#endregion
