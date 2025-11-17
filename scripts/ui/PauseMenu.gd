extends Control

@onready var main_panel: Panel = $Panel
@onready var resume_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/ResumeButton
@onready var settings_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/SettingsButton
@onready var quit_button: Button = $Panel/HBoxContainer/ButtonPanel/VBoxContainer/QuitButton
@onready var settings_menu: Control = $SettingsMenu
@onready var inventory_list: RichTextLabel = $Panel/HBoxContainer/InventoryPanel/VBoxContainer/InventoryList

var player_ref: Node = null


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE  # Start with input disabled
	visible = false
	add_to_group("pause_menu")
	set_process_unhandled_input(false)  # Disable input processing initially
	resume_button.pressed.connect(_on_resume_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	# Disable ESC cancel action on buttons to prevent double-triggering
	resume_button.shortcut_in_tooltip = false
	settings_button.shortcut_in_tooltip = false
	quit_button.shortcut_in_tooltip = false


func capture_player(player: Node) -> void:
	player_ref = player
	_refresh_inventory()


func show_menu(paused: bool) -> void:
	visible = paused
	if paused:
		main_panel.visible = true
		if settings_menu:
			settings_menu.hide()
		# Wait one frame before grabbing focus to avoid immediate ESC trigger
		call_deferred("_grab_focus_safe")
		# Defer enabling input processing to avoid processing the same ESC that opened the menu
		call_deferred("_enable_input_processing")
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		mouse_filter = MOUSE_FILTER_STOP  # Enable input when visible
		_refresh_inventory()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if settings_menu:
			settings_menu.hide()
		mouse_filter = MOUSE_FILTER_IGNORE  # Disable input when hidden
		set_process_unhandled_input(false)  # Disable input processing immediately when hidden
		# Release focus from all buttons when hiding
		if resume_button and resume_button.has_focus():
			resume_button.release_focus()
		if settings_button and settings_button.has_focus():
			settings_button.release_focus()
		if quit_button and quit_button.has_focus():
			quit_button.release_focus()


func _on_resume_pressed() -> void:
	# Only process if menu is actually visible
	if not visible:
		return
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
		if not settings_menu.back_pressed.is_connected(_on_settings_back_pressed):
			settings_menu.back_pressed.connect(_on_settings_back_pressed, CONNECT_ONE_SHOT)
		main_panel.visible = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_settings_back_pressed() -> void:
	if settings_menu:
		settings_menu.hide_menu()
	main_panel.visible = true
	call_deferred("_grab_focus_safe")


func _grab_focus_safe() -> void:
	# Safely grab focus after a frame delay to prevent ESC double-trigger
	if visible and resume_button:
		resume_button.grab_focus()


func _enable_input_processing() -> void:
	# Enable input processing after a frame delay to avoid processing the same ESC that opened the menu
	if visible:
		set_process_unhandled_input(true)


func _unhandled_input(event: InputEvent) -> void:
	# Allow ESC (ui_cancel) to close the pause menu while it's open.
	# Only handle ESC if the menu is actually visible
	if not visible or not is_inside_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()  # Mark as handled so Player doesn't also process it
		# Only close if we're not in settings
		if not settings_menu or not settings_menu.visible:
			_on_resume_pressed()
		elif settings_menu and settings_menu.has_method("hide_menu"):
			settings_menu.hide_menu()
			main_panel.visible = true
			call_deferred("_grab_focus_safe")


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
