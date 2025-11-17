extends Control

signal name_submitted(name: String)

@onready var panel: Panel = $Panel
@onready var name_input: LineEdit = $Panel/VBoxContainer/NameInput
@onready var submit_button: Button = $Panel/VBoxContainer/SubmitButton

var callback: Callable


func _ready() -> void:
	hide()
	process_mode = PROCESS_MODE_ALWAYS
	submit_button.pressed.connect(_on_submit_pressed)
	name_input.text_submitted.connect(_on_name_submitted_text)


func open(submit_callback: Callable) -> void:
	callback = submit_callback
	show()
	name_input.text = "Player"
	name_input.grab_focus()
	name_input.select_all()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_submit_pressed() -> void:
	var name_text := name_input.text.strip_edges()
	if name_text.is_empty():
		name_text = "Player"
	_submit_name(name_text)


func _on_name_submitted_text(_text: String) -> void:
	_on_submit_pressed()


func _submit_name(player_name: String) -> void:
	hide()
	name_submitted.emit(player_name)
	if callback.is_valid():
		callback.call(player_name)

