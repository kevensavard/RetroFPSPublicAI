extends Control

@onready var main_panel: Panel = $Panel
@onready var resume_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/ResumeButton
@onready var settings_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/SettingsButton
@onready var quit_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/QuitButton
@onready var settings_menu: Control = $SettingsMenu
@onready var inventory_list: RichTextLabel = $Panel/HBoxContainer/InventoryPanel/VBoxContainer/InventoryList

var player_ref: Node = null


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	add_to_group("pause_menu")
	resume_button.pressed.connect(_on_resume_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func capture_player(player: Node) -> void:
	player_ref = player
	_refresh_inventory()


func show_menu(paused: bool) -> void:
	visible = paused
	if paused:
		main_panel.visible = true
		if settings_menu:
			settings_menu.hide()
		resume_button.grab_focus()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_inventory()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if settings_menu:
			settings_menu.hide()


func _on_resume_pressed() -> void:
	_play_click()
	if player_ref and player_ref.has_method("_toggle_pause"):
		player_ref._toggle_pause()
	else:
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		show_menu(false)


func _on_quit_pressed() -> void:
	_play_click()
	get_tree().quit()


func _on_settings_pressed() -> void:
	_play_click()
	if settings_menu:
		settings_menu.show_menu()
		settings_menu.back_pressed.connect(_on_settings_back_pressed, CONNECT_ONE_SHOT)
		main_panel.visible = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_settings_back_pressed() -> void:
	if settings_menu:
		settings_menu.hide_menu()
	main_panel.visible = true
	resume_button.grab_focus()


func _play_click() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()


func _refresh_inventory() -> void:
	if not inventory_list:
		return
	if not player_ref or not player_ref.has_method("get_upgrade_list"):
		inventory_list.bbcode_text = "[i]No upgrades yet[/i]"
		return
	var upgrades: Array = player_ref.get_upgrade_list()
	if upgrades.is_empty():
		inventory_list.bbcode_text = "[i]No upgrades yet[/i]"
		return
	var builder := ""
	for upgrade in upgrades:
		var label: String = upgrade.get("label", "Upgrade")
		var description: String = upgrade.get("description", "")
		builder += "[color=#ff6b7f]•[/color] [b]%s[/b]\n[color=#bbbbbb]%s[/color]\n\n" % [label, description]
	inventory_list.bbcode_text = builder.strip_edges()
