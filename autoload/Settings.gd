extends Node

signal settings_changed

var mouse_sensitivity: float = 1.0
var master_volume: float = 1.0
var fx_volume: float = 1.0
var music_volume: float = 1.0
var fov: int = 75
var fullscreen: bool = true  # Default to fullscreen
var resolution: Vector2i = Vector2i(1920, 1080)  # Default resolution
var keybinds: Dictionary = {}  # action_name -> Array of InputEvent

const CONFIG_PATH := "user://settings.cfg"


func _ready() -> void:
	# Ensure audio buses exist before any audio starts
	_ensure_bus("Master")
	_ensure_bus("Music")
	_ensure_bus("SFX")
	print("[Settings] Buses ready:", AudioServer.get_bus_count())
	
	# Check if this is first run (no config file exists)
	var cfg := ConfigFile.new()
	var is_first_run := cfg.load(CONFIG_PATH) != OK
	
	load_settings()
	
	# On first run, ensure we start in fullscreen
	if is_first_run:
		fullscreen = true
		# Set resolution to screen size on first run
		var screen_size := DisplayServer.screen_get_size()
		resolution = screen_size
	
	apply_settings()
	print("[Settings] Volumes applied Master=", master_volume, " Music=", music_volume, " SFX=", fx_volume)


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
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# When exiting fullscreen, set to saved resolution
		DisplayServer.window_set_size(resolution)
	settings_changed.emit()


func set_resolution(new_resolution: Vector2i) -> void:
	resolution = new_resolution
	if not fullscreen:
		DisplayServer.window_set_size(resolution)
		# Center window when in windowed mode
		var screen_size := DisplayServer.screen_get_size()
		var window_pos := (screen_size - resolution) / 2
		DisplayServer.window_set_position(window_pos)
	settings_changed.emit()


func get_available_resolutions() -> Array[Vector2i]:
	# Get common resolutions
	var resolutions: Array[Vector2i] = [
		Vector2i(640, 480),
		Vector2i(800, 600),
		Vector2i(1024, 768),
		Vector2i(1280, 720),
		Vector2i(1280, 1024),
		Vector2i(1366, 768),
		Vector2i(1440, 900),
		Vector2i(1600, 900),
		Vector2i(1680, 1050),
		Vector2i(1920, 1080),
		Vector2i(1920, 1200),
		Vector2i(2560, 1440),
		Vector2i(3840, 2160),
	]
	# Get current screen resolution and add it if not in list
	var screen_size := DisplayServer.screen_get_size()
	if not resolutions.has(screen_size):
		resolutions.append(screen_size)
	# Sort by width then height
	resolutions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x == b.x:
			return a.y < b.y
		return a.x < b.x
	)
	return resolutions


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fx_volume", fx_volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "resolution_x", resolution.x)
	cfg.set_value("settings", "resolution_y", resolution.y)
	
	# Save keybinds
	for action_name in keybinds.keys():
		var events := keybinds[action_name] as Array
		var event_strings: Array[String] = []
		for event in events:
			if event is InputEventKey:
				event_strings.append("key:" + str(event.keycode))
			elif event is InputEventMouseButton:
				event_strings.append("mouse:" + str(event.button_index))
		cfg.set_value("keybinds", action_name, event_strings)
	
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
		# Load resolution, default to screen size if not set
		var screen_size := DisplayServer.screen_get_size()
		resolution = Vector2i(
			cfg.get_value("settings", "resolution_x", screen_size.x),
			cfg.get_value("settings", "resolution_y", screen_size.y)
		)
		
		# Load keybinds
		if cfg.has_section("keybinds"):
			for action_name in cfg.get_section_keys("keybinds"):
				var event_strings: Array = cfg.get_value("keybinds", action_name, [])
				var events: Array[InputEvent] = []
				for event_str in event_strings:
					var parts: PackedStringArray = event_str.split(":")
					if parts.size() == 2:
						if parts[0] == "key":
							var ev := InputEventKey.new()
							ev.keycode = int(parts[1]) as Key
							events.append(ev)
						elif parts[0] == "mouse":
							var ev := InputEventMouseButton.new()
							ev.button_index = int(parts[1]) as MouseButton
							events.append(ev)
				keybinds[action_name] = events
	else:
		save_settings()


func get_keybinds() -> Dictionary:
	return keybinds.duplicate()


func set_keybind(action_name: String, events: Array) -> void:
	keybinds[action_name] = events.duplicate()
	save_settings()


func apply_settings() -> void:
	set_mouse_sensitivity(mouse_sensitivity)
	set_master_volume(master_volume)
	set_fx_volume(fx_volume)
	set_music_volume(music_volume)
	set_fov(fov)
	set_fullscreen(fullscreen)
	set_resolution(resolution)


func _set_bus_volume(bus_name: String, volume: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		# Bus doesn't exist - create it
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, bus_name)
		# If not Master, route it through Master
		if bus_name != "Master":
			var master_idx := AudioServer.get_bus_index("Master")
			if master_idx != -1:
				AudioServer.set_bus_send(bus_idx, "Master")
	AudioServer.set_bus_volume_db(bus_idx, linear_to_db(volume))
	print("[Settings] Set bus", bus_name, "to", volume, "(db=", linear_to_db(volume), ")")


func _ensure_bus(name: String) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, name)
		if name != "Master":
			AudioServer.set_bus_send(idx, "Master")
