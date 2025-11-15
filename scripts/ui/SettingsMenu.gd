extends Control

signal back_pressed

@onready var settings := get_node("/root/Settings")

@onready var sensitivity_slider: HSlider = $Panel/VBoxContainer/SensitivitySlider
@onready var volume_slider: HSlider = $Panel/VBoxContainer/VolumeSlider
@onready var fx_slider: HSlider = $Panel/VBoxContainer/FXSlider
@onready var music_slider: HSlider = $Panel/VBoxContainer/MusicSlider
@onready var fov_slider: HSlider = $Panel/VBoxContainer/FOVSlider
@onready var fullscreen_check: CheckBox = $Panel/VBoxContainer/FullscreenCheck
@onready var back_button: Button = $Panel/VBoxContainer/BackButton


func _ready() -> void:
	hide()
	_sync_from_settings()
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	volume_slider.value_changed.connect(_on_volume_changed)
	fx_slider.value_changed.connect(_on_fx_volume_changed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	fov_slider.value_changed.connect(_on_fov_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_on_back_pressed)


func show_menu() -> void:
	_sync_from_settings()
	modulate = Color(1, 1, 1, 1)
	show()


func hide_menu() -> void:
	hide()
	modulate = Color(1, 1, 1, 0)


func _sync_from_settings() -> void:
	if not settings:
		return
	sensitivity_slider.value = settings.mouse_sensitivity
	volume_slider.value = settings.master_volume
	fx_slider.value = settings.fx_volume
	music_slider.value = settings.music_volume
	fov_slider.value = settings.fov
	fullscreen_check.button_pressed = settings.fullscreen


func _on_sensitivity_changed(value: float) -> void:
	if not settings:
		return
	settings.set_mouse_sensitivity(value)
	settings.save_settings()


func _on_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_master_volume(value)
	settings.save_settings()


func _on_fx_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_fx_volume(value)
	settings.save_settings()


func _on_music_volume_changed(value: float) -> void:
	if not settings:
		return
	settings.set_music_volume(value)
	settings.save_settings()


func _on_fov_changed(value: float) -> void:
	if not settings:
		return
	settings.set_fov(int(value))
	settings.save_settings()


func _on_fullscreen_toggled(pressed: bool) -> void:
	if not settings:
		return
	settings.set_fullscreen(pressed)
	settings.save_settings()


func _on_back_pressed() -> void:
	_play_click()
	hide_menu()
	back_pressed.emit()


func _play_click() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
