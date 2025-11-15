extends Node

var actions: Dictionary = {}


func _ready() -> void:
	actions = {
		"move_forward": [_key(KEY_W)],
		"move_back": [_key(KEY_S)],
		"move_left": [_key(KEY_A)],
		"move_right": [_key(KEY_D)],
		"jump": [_key(KEY_SPACE)],
		"fire": [_mouse_button(MOUSE_BUTTON_LEFT)],
		"sprint": [_key(KEY_SHIFT)],
		"slide": [_key(KEY_CTRL)],
		"wallrun": [_key(KEY_ALT)],
		"reload": [_key(KEY_R)],
		"ui_cancel": [_key(KEY_ESCAPE)],
		"look_x": [],
		"look_y": []
	}
	for action_name in actions.keys():
		_register_action(action_name, actions[action_name])


func _register_action(action_name: String, events: Array) -> void:
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name)
	for event in events:
		InputMap.action_add_event(action_name, event)


static func _key(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	return ev


static func _mouse_button(button_index: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index
	return ev

