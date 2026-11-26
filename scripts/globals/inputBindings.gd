extends Node

# Add this script as the InputBindings autoload so controls load before scenes.
const DEFAULT_SAVE_PATH: String = "user://input_bindings.cfg"
static var default_bindings: Dictionary = {}


func _enter_tree() -> void:
	load_saved_bindings()


static func capture_defaults() -> void:
	for action in InputMap.get_actions():
		if default_bindings.has(action):
			continue
		var events: Array[InputEvent] = []
		for event in InputMap.action_get_events(action):
			events.append(event.duplicate())
		default_bindings[action] = events


static func load_saved_bindings(save_path: String = DEFAULT_SAVE_PATH) -> void:
	capture_defaults()
	var config := ConfigFile.new()

	if config.load(save_path) != OK:
		return

	if not config.has_section("bindings"):
		return

	for action in config.get_section_keys("bindings"):
		if not InputMap.has_action(action):
			continue

		if not config.has_section_key(
			"bindings",
			str(action)
		):
			continue

		var saved_events: Array = config.get_value(
			"bindings",
			str(action),
			[]
		)

		var restored_events: Array[InputEvent] = []

		for data in saved_events:
			if not data is Dictionary:
				continue

			var event: InputEvent = null

			match data.get("type", ""):
				"key":
					var key_event := InputEventKey.new()

					key_event.keycode = data.get(
						"keycode",
						0
					)

					key_event.physical_keycode = data.get(
						"physical_keycode",
						0
					)

					key_event.shift_pressed = data.get(
						"shift",
						false
					)

					key_event.ctrl_pressed = data.get(
						"ctrl",
						false
					)

					key_event.alt_pressed = data.get(
						"alt",
						false
					)

					key_event.meta_pressed = data.get(
						"meta",
						false
					)

					event = key_event

				"button":
					var button_event := (
						InputEventJoypadButton.new()
					)

					button_event.button_index = data.get(
						"button_index",
						0
					)

					button_event.device = -1
					event = button_event

				"axis":
					var axis_event := (
						InputEventJoypadMotion.new()
					)

					axis_event.axis = data.get(
						"axis",
						0
					)

					axis_event.axis_value = data.get(
						"axis_value",
						1.0
					)

					axis_event.device = -1
					event = axis_event

			if event != null:
				restored_events.append(event)

		InputMap.action_erase_events(action)

		for event in restored_events:
			InputMap.action_add_event(action, event)

