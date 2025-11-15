extends Node

signal settings_changed

var mouse_sensitivity: float = 1.0
var master_volume: float = 1.0
var fx_volume: float = 1.0
var music_volume: float = 1.0
var fov: int = 75
var fullscreen: bool = false

const CONFIG_PATH := "user://settings.cfg"


func _ready() -> void:
	load_settings()
	apply_settings()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clamp(value, 0.1, 5.0)
	settings_changed.emit()


func set_master_volume(value: float) -> void:
	master_volume = clamp(value, 0.0, 1.0)
	_set_bus_volume("Master", master_volume)
	settings_changed.emit()


func set_fx_volume(value: float) -> void:
	fx_volume = clamp(value, 0.0, 1.0)
	_set_bus_volume("SFX", fx_volume)
	settings_changed.emit()


func set_music_volume(value: float) -> void:
	music_volume = clamp(value, 0.0, 1.0)
	_set_bus_volume("Music", music_volume)
	settings_changed.emit()


func set_fov(value: float) -> void:
	fov = clamp(value, 60, 110)
	settings_changed.emit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	settings_changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fx_volume", fx_volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.save(CONFIG_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		mouse_sensitivity = cfg.get_value("settings", "mouse_sensitivity", mouse_sensitivity)
		master_volume = cfg.get_value("settings", "master_volume", master_volume)
		fx_volume = cfg.get_value("settings", "fx_volume", fx_volume)
		music_volume = cfg.get_value("settings", "music_volume", music_volume)
		fov = cfg.get_value("settings", "fov", fov)
		fullscreen = cfg.get_value("settings", "fullscreen", fullscreen)
	else:
		save_settings()


func apply_settings() -> void:
	set_mouse_sensitivity(mouse_sensitivity)
	set_master_volume(master_volume)
	set_fx_volume(fx_volume)
	set_music_volume(music_volume)
	set_fov(fov)
	set_fullscreen(fullscreen)


func _set_bus_volume(bus_name: String, volume: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	AudioServer.set_bus_volume_db(bus_idx, linear_to_db(volume))
