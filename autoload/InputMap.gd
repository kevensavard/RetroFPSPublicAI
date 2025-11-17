extends Node

var actions: Dictionary = {}
var default_actions: Dictionary = {}


func _ready() -> void:
	# Define default keybinds
	default_actions = {
		"move_forward": [_key(KEY_W)],
		"move_back": [_key(KEY_S)],
		"move_left": [_key(KEY_A)],
		"move_right": [_key(KEY_D)],
		"jump": [_key(KEY_SPACE)],
		"fire": [_mouse_button(MOUSE_BUTTON_LEFT)],
		"sprint": [_key(KEY_SHIFT)],
		"slide": [_key(KEY_CTRL)],
		"wallrun": [_key(KEY_ALT)],
		"dash": [_key(KEY_SHIFT)],
		"reload": [_key(KEY_R)],
		"ui_cancel": [_key(KEY_ESCAPE)],
		"look_x": [],
		"look_y": []
	}
	
	# Load saved keybinds from Settings, or use defaults
	actions = default_actions.duplicate()
	var settings := get_node_or_null("/root/Settings")
	if settings:
		var saved_keybinds: Dictionary = settings.get_keybinds()
		if saved_keybinds.is_empty():
			# First time - save defaults to Settings
			for action_name in default_actions.keys():
				settings.set_keybind(action_name, default_actions[action_name].duplicate())
		else:
			# Load saved keybinds
			for action_name in saved_keybinds.keys():
				if action_name in actions:
					actions[action_name] = saved_keybinds[action_name]
	
	for action_name in actions.keys():
		_register_action(action_name, actions[action_name])


func rebind_action(action_name: String, events: Array) -> void:
	if not action_name in actions:
		return
	actions[action_name] = events.duplicate()
	_register_action(action_name, actions[action_name])
	
	# Save to Settings
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.set_keybind(action_name, events)


func reset_action_to_default(action_name: String) -> void:
	if not action_name in default_actions:
		return
	if not action_name in actions:
		return
	rebind_action(action_name, default_actions[action_name].duplicate())


func reset_all_to_defaults() -> void:
	for action_name in default_actions.keys():
		rebind_action(action_name, default_actions[action_name].duplicate())


func get_action_display_name(action_name: String) -> String:
	match action_name:
		"move_forward":
			return "Move Forward"
		"move_back":
			return "Move Back"
		"move_left":
			return "Move Left"
		"move_right":
			return "Move Right"
		"jump":
			return "Jump"
		"fire":
			return "Fire"
		"sprint":
			return "Sprint"
		"slide":
			return "Slide"
		"wallrun":
			return "Wall Run"
		"dash":
			return "Dash"
		"reload":
			return "Reload"
		"ui_cancel":
			return "Pause/Menu"
		_:
			return action_name.capitalize()


func get_key_display_string(action_name: String) -> String:
	if not action_name in actions:
		return "Unbound"
	var events := actions[action_name] as Array
	if events.is_empty():
		return "Unbound"
	
	var display_strings: Array[String] = []
	for event in events:
		if event is InputEventKey:
			display_strings.append(OS.get_keycode_string(event.keycode))
		elif event is InputEventMouseButton:
			match event.button_index:
				MOUSE_BUTTON_LEFT:
					display_strings.append("Left Click")
				MOUSE_BUTTON_RIGHT:
					display_strings.append("Right Click")
				MOUSE_BUTTON_MIDDLE:
					display_strings.append("Middle Click")
				MOUSE_BUTTON_WHEEL_UP:
					display_strings.append("Wheel Up")
				MOUSE_BUTTON_WHEEL_DOWN:
					display_strings.append("Wheel Down")
				_:
					display_strings.append("Mouse " + str(event.button_index))
	
	return ", ".join(display_strings)


func _register_action(action_name: String, events: Array) -> void:
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name)
	for event in events:
		InputMap.action_add_event(action_name, event)


static func _key(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode as Key
	return ev


static func _mouse_button(button_index: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index as MouseButton
	return ev
