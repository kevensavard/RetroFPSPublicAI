extends Control

signal back_pressed

@onready var settings := get_node("/root/Settings")

# Tab buttons
@onready var general_tab: Button = $Panel/VBoxContainer/TabContainer/GeneralTab
@onready var audio_tab: Button = $Panel/VBoxContainer/TabContainer/AudioTab
@onready var video_tab: Button = $Panel/VBoxContainer/TabContainer/VideoTab
@onready var controls_tab: Button = $Panel/VBoxContainer/TabContainer/ControlsTab

# Scroll container for all content
@onready var scroll_container: ScrollContainer = $Panel/VBoxContainer/MainScrollContainer
@onready var content_container: VBoxContainer = $Panel/VBoxContainer/MainScrollContainer/ContentContainer

# General tab
@onready var sensitivity_slider: HSlider = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/GeneralTab/SensitivitySlider
@onready var sensitivity_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/GeneralTab/SensitivityLabel

# Audio tab
@onready var volume_slider: HSlider = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/VolumeSlider
@onready var volume_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/VolumeLabel
@onready var fx_slider: HSlider = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/FXSlider
@onready var fx_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/FXLabel
@onready var music_slider: HSlider = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/MusicSlider
@onready var music_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/AudioTab/MusicLabel

# Video tab
@onready var fov_slider: HSlider = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/VideoTab/FOVSlider
@onready var fov_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/VideoTab/FOVLabel
@onready var resolution_option: OptionButton = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/VideoTab/ResolutionOption
@onready var resolution_label: Label = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/VideoTab/ResolutionLabel
@onready var fullscreen_check: CheckBox = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/VideoTab/FullscreenCheck

# Controls tab
@onready var controls_list: VBoxContainer = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/ControlsTab/ControlsList
@onready var reset_controls_button: Button = $Panel/VBoxContainer/MainScrollContainer/ContentContainer/ControlsTab/ResetControlsButton

# Buttons
@onready var back_button: Button = $Panel/VBoxContainer/ButtonContainer/BackButton
@onready var apply_button: Button = $Panel/VBoxContainer/ButtonContainer/ApplyButton

var input_config: Node = null
var rebinding_action: String = ""
var rebinding_button: Button = null
var current_tab: String = "general"


func _ready() -> void:
	hide()
	input_config = get_node_or_null("/root/InputConfig")
	_setup_tabs()
	_populate_resolutions()
	_sync_from_settings()
	_populate_controls()
	_connect_signals()
	_show_tab("general")
	set_process_unhandled_input(true)


func _setup_tabs() -> void:
	if general_tab:
		general_tab.pressed.connect(_on_general_tab_pressed)
	if audio_tab:
		audio_tab.pressed.connect(_on_audio_tab_pressed)
	if video_tab:
		video_tab.pressed.connect(_on_video_tab_pressed)
	if controls_tab:
		controls_tab.pressed.connect(_on_controls_tab_pressed)


func _connect_signals() -> void:
	if sensitivity_slider:
		sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	if volume_slider:
		volume_slider.value_changed.connect(_on_volume_changed)
	if fx_slider:
		fx_slider.value_changed.connect(_on_fx_volume_changed)
	if music_slider:
		music_slider.value_changed.connect(_on_music_volume_changed)
	if fov_slider:
		fov_slider.value_changed.connect(_on_fov_changed)
	if resolution_option:
		resolution_option.item_selected.connect(_on_resolution_selected)
	if fullscreen_check:
		fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	if reset_controls_button:
		reset_controls_button.pressed.connect(_on_reset_controls_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)
	if apply_button:
		apply_button.pressed.connect(_on_apply_pressed)


func show_menu() -> void:
	_sync_from_settings()
	_populate_controls()
	_show_tab(current_tab)
	modulate = Color(1, 1, 1, 1)
	show()


func hide_menu() -> void:
	_cancel_rebind()  # Cancel any active rebinding
	hide()
	modulate = Color(1, 1, 1, 0)


func _show_tab(tab_name: String) -> void:
	current_tab = tab_name
	
	# Hide all tabs
	if content_container:
		for child in content_container.get_children():
			if child is Control:
				child.visible = false
	
	# Show selected tab
	var tab_container: Control = null
	match tab_name:
		"general":
			tab_container = content_container.get_node_or_null("GeneralTab")
			if general_tab:
				general_tab.button_pressed = true
		"audio":
			tab_container = content_container.get_node_or_null("AudioTab")
			if audio_tab:
				audio_tab.button_pressed = true
		"video":
			tab_container = content_container.get_node_or_null("VideoTab")
			if video_tab:
				video_tab.button_pressed = true
		"controls":
			tab_container = content_container.get_node_or_null("ControlsTab")
			if controls_tab:
				controls_tab.button_pressed = true
	
	if tab_container:
		tab_container.visible = true
	
	# Unpress other tabs
	_unpress_other_tabs(tab_name)


func _unpress_other_tabs(active_tab: String) -> void:
	if active_tab != "general" and general_tab:
		general_tab.button_pressed = false
	if active_tab != "audio" and audio_tab:
		audio_tab.button_pressed = false
	if active_tab != "video" and video_tab:
		video_tab.button_pressed = false
	if active_tab != "controls" and controls_tab:
		controls_tab.button_pressed = false


func _on_general_tab_pressed() -> void:
	_play_click()
	_show_tab("general")


func _on_audio_tab_pressed() -> void:
	_play_click()
	_show_tab("audio")


func _on_video_tab_pressed() -> void:
	_play_click()
	_show_tab("video")


func _on_controls_tab_pressed() -> void:
	_play_click()
	_show_tab("controls")


func _sync_from_settings() -> void:
	if not settings:
		return
	if sensitivity_slider:
		sensitivity_slider.value = settings.mouse_sensitivity
	if volume_slider:
		volume_slider.value = settings.master_volume
	if fx_slider:
		fx_slider.value = settings.fx_volume
	if music_slider:
		music_slider.value = settings.music_volume
	if fov_slider:
		fov_slider.value = settings.fov
	if resolution_option:
		# Find and select current resolution
		var current_res: Vector2i = settings.resolution
		var resolutions: Array[Vector2i] = settings.get_available_resolutions()
		for i in range(resolutions.size()):
			if resolutions[i] == current_res:
				resolution_option.selected = i
				break
		# Disable resolution dropdown when fullscreen is enabled
		resolution_option.disabled = settings.fullscreen
	if fullscreen_check:
		fullscreen_check.button_pressed = settings.fullscreen


func _on_sensitivity_changed(value: float) -> void:
	if not settings:
		return
	settings.set_mouse_sensitivity(value)


func _on_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_master_volume(value)


func _on_fx_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_fx_volume(value)


func _on_music_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_music_volume(value)


func _on_fov_changed(value: float) -> void:
	if not settings:
		return
	settings.set_fov(int(value))


func _populate_resolutions() -> void:
	if not resolution_option or not settings:
		return
	
	resolution_option.clear()
	var resolutions: Array[Vector2i] = settings.get_available_resolutions()
	for res in resolutions:
		resolution_option.add_item("%d x %d" % [res.x, res.y])


func _on_resolution_selected(index: int) -> void:
	if not settings:
		return
	var resolutions: Array[Vector2i] = settings.get_available_resolutions()
	if index >= 0 and index < resolutions.size():
		settings.set_resolution(resolutions[index])


func _on_fullscreen_toggled(pressed: bool) -> void:
	if not settings:
		return
	settings.set_fullscreen(pressed)
	# When exiting fullscreen, enable resolution dropdown
	if resolution_option:
		resolution_option.disabled = pressed


func _on_apply_pressed() -> void:
	_play_click()
	if settings:
		settings.save_settings()


func _on_back_pressed() -> void:
	_play_click()
	# Apply settings before going back
	if settings:
		settings.save_settings()
	hide_menu()
	back_pressed.emit()


func _play_click() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()


func _populate_controls() -> void:
	if not controls_list or not input_config:
		return
	
	# Clear existing control entries
	for child in controls_list.get_children():
		child.queue_free()
	
	# Get list of actions to display (excluding look_x and look_y)
	var actions_to_display := ["move_forward", "move_back", "move_left", "move_right", "jump", "fire", "sprint", "slide", "wallrun", "dash", "reload", "ui_cancel"]
	
	# Create control entries
	for action_name in actions_to_display:
		var entry := HBoxContainer.new()
		entry.custom_minimum_size = Vector2(0, 32)
		
		var label := Label.new()
		label.text = input_config.get_action_display_name(action_name)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color.WHITE)
		entry.add_child(label)
		
		var key_button := Button.new()
		key_button.text = input_config.get_key_display_string(action_name)
		key_button.custom_minimum_size = Vector2(150, 0)
		key_button.pressed.connect(_on_key_button_pressed.bind(action_name, key_button))
		entry.add_child(key_button)
		
		var reset_button := Button.new()
		reset_button.text = "Reset"
		reset_button.custom_minimum_size = Vector2(70, 0)
		reset_button.pressed.connect(_on_reset_key_pressed.bind(action_name, key_button))
		entry.add_child(reset_button)
		
		controls_list.add_child(entry)


func _on_key_button_pressed(action_name: String, button: Button) -> void:
	if rebinding_action != "":
		# Cancel previous rebind
		_cancel_rebind()
	
	rebinding_action = action_name
	rebinding_button = button
	button.text = "Press Key..."


func _on_reset_key_pressed(action_name: String, button: Button) -> void:
	_play_click()
	if not input_config:
		return
	
	input_config.reset_action_to_default(action_name)
	button.text = input_config.get_key_display_string(action_name)


func _on_reset_controls_pressed() -> void:
	_play_click()
	if not input_config:
		return
	
	input_config.reset_all_to_defaults()
	_populate_controls()


func _cancel_rebind() -> void:
	if rebinding_action != "" and rebinding_button:
		if input_config:
			rebinding_button.text = input_config.get_key_display_string(rebinding_action)
	rebinding_action = ""
	rebinding_button = null


func _unhandled_input(event: InputEvent) -> void:
	if rebinding_action == "":
		return
	if not visible:
		return
	
	# Ignore mouse movement
	if event is InputEventMouseMotion:
		return
	
	# Only accept key or mouse button events
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	
	# Don't allow rebinding to escape (needed for pause menu)
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		if rebinding_action != "ui_cancel":
			_cancel_rebind()
		return
	
	# Don't allow rebinding the same action that's being rebound
	if event.is_action(rebinding_action):
		_cancel_rebind()
		return
	
	_play_click()
	
	# Create new event array with just this event
	var new_events: Array[InputEvent] = [event]
	
	# Save the rebind
	if input_config:
		input_config.rebind_action(rebinding_action, new_events)
		if rebinding_button:
			rebinding_button.text = input_config.get_key_display_string(rebinding_action)
	
	rebinding_action = ""
	rebinding_button = null
	get_viewport().set_input_as_handled()
