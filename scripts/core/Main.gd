extends Node

@export var arena_scene: PackedScene = preload("res://scenes/arena/Arena.tscn")
@export var player_scene: PackedScene = preload("res://scenes/player/Player.tscn")
@export var crosshair_scene: PackedScene = preload("res://scenes/ui/Crosshair.tscn")
@export var pause_menu_scene: PackedScene = preload("res://scenes/ui/PauseMenu.tscn")
@export var boss_health_bar_scene: PackedScene = preload("res://scenes/ui/BossHealthBar.tscn")
@export var score_ui_scene: PackedScene = preload("res://scenes/ui/ScoreUI.tscn")
const GAME_MUSIC: AudioStream = preload("res://assets/sound/gamemusic.wav")
var arena_instance: Node3D
var player_instance: CharacterBody3D
var spawner: Node3D
var crosshair_instance: CanvasLayer
var pause_menu_instance: CanvasLayer
var boss_health_bar_instance: CanvasLayer
var score_ui_instance: Control
var player_upgrade_handler: Node
var music_player: AudioStreamPlayer = null
var hit_flash_overlay: ColorRect = null
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController
@onready var level_system: Node = get_node("/root/LevelSystem")
@onready var wave_manager: Node3D = $WaveManager
@onready var wave_label_instance: CanvasLayer = $WaveLabel
@onready var upgrade_menu: CanvasLayer = $UpgradeMenu


func _ready() -> void:
	randomize()
	# Reset upgrade tracker at start of new run (additive only)
	var upgrade_tracker := get_node_or_null("/root/UpgradeTracker")
	if upgrade_tracker and upgrade_tracker.has_method("reset"):
		upgrade_tracker.reset()
	if level_system and level_system.has_method("reset"):
		level_system.reset()
		_apply_meta_progression()
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system and score_system.has_method("reset"):
		score_system.reset()
	# Reset weapon system to pistol
	var weapon_system := get_node_or_null("/root/WeaponSystem")
	if weapon_system:
		weapon_system.current_weapon = "pistol"
		weapon_system.has_selected_weapon = false
	_setup_music()
	instantiate_arena()
	spawn_player()
	_spawn_crosshair()
	_spawn_pause_menu()
	_spawn_boss_health_bar()
	_spawn_score_ui()
	_spawn_hit_flash_overlay()
	# Connect hit flash overlay to player after both are created
	if player_instance and hit_flash_overlay and player_instance.has_method("set_hit_flash_overlay"):
		player_instance.set_hit_flash_overlay(hit_flash_overlay)
	if game_state:
		game_state.start_run()
		if not game_state.player_died.is_connected(_on_player_died):
			game_state.player_died.connect(_on_player_died)
	if level_system and level_system.has_signal("level_up"):
		level_system.level_up.connect(_on_level_up)
	if upgrade_menu and upgrade_menu.has_signal("upgrade_selected"):
		upgrade_menu.upgrade_selected.connect(_on_upgrade_selected)
	if wave_manager:
		if wave_manager.has_signal("wave_started"):
			wave_manager.wave_started.connect(_on_wave_started)
		if wave_manager.has_signal("wave_finished"):
			wave_manager.wave_finished.connect(_on_wave_finished)
		if wave_manager.has_signal("boss_spawned"):
			wave_manager.boss_spawned.connect(_on_boss_spawned)


func instantiate_arena() -> void:
	if arena_instance:
		arena_instance.queue_free()
	if not arena_scene:
		return
	arena_instance = arena_scene.instantiate()
	add_child(arena_instance)
	spawner = arena_instance.get_node_or_null("Spawner")
	if not spawner:
		spawner = arena_instance


func _setup_music() -> void:
	if music_player and is_instance_valid(music_player):
		# Ensure it's playing when a new run starts
		if not music_player.playing:
			music_player.play()
		return
	music_player = AudioStreamPlayer.new()
	music_player.name = "GameMusic"
	music_player.stream = GAME_MUSIC
	music_player.autoplay = false
	music_player.bus = "Music"
	music_player.volume_db = 0.0
	add_child(music_player)
	if not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)
	music_player.play()


func _on_music_finished() -> void:
	if music_player and is_instance_valid(music_player):
		music_player.play()


func spawn_player() -> void:
	if not player_scene:
		return
	player_instance = player_scene.instantiate()
	var final_transform := Transform3D()
	var spawn_marker := arena_instance.get_node_or_null("PlayerSpawn")
	if spawn_marker:
		var marker_transform: Transform3D = arena_instance.global_transform * spawn_marker.transform
		final_transform = marker_transform
	else:
		final_transform = player_instance.global_transform
	player_instance.global_transform = final_transform
	add_child(player_instance)
	player_upgrade_handler = player_instance.get_node_or_null("UpgradeHandler")


func _spawn_crosshair() -> void:
	if crosshair_instance or not crosshair_scene:
		return
	crosshair_instance = crosshair_scene.instantiate()
	if crosshair_instance:
		add_child(crosshair_instance)


func _spawn_pause_menu() -> void:
	if pause_menu_instance or not pause_menu_scene:
		return
	pause_menu_instance = pause_menu_scene.instantiate()
	if pause_menu_instance:
		add_child(pause_menu_instance)


func _spawn_boss_health_bar() -> void:
	if boss_health_bar_instance or not boss_health_bar_scene:
		return
	boss_health_bar_instance = boss_health_bar_scene.instantiate()
	if boss_health_bar_instance:
		add_child(boss_health_bar_instance)
		if boss_health_bar_instance.has_method("hide_bar"):
			boss_health_bar_instance.hide_bar()


func _on_player_died() -> void:
	if wave_manager and wave_manager.has_method("stop_waves"):
		wave_manager.stop_waves()
	# Show name input popup (additive only - doesn't break existing logic)
	Engine.time_scale = 0.0
	get_tree().paused = true
	var popup_scene := preload("res://scenes/ui/NameInputPopup.tscn")
	if popup_scene:
		var popup := popup_scene.instantiate()
		add_child(popup)
		popup.open(Callable(self, "_on_name_submitted"))
	else:
		# Fallback if popup doesn't exist
		if _handle_game_over():
			return
		get_tree().reload_current_scene()


func _on_wave_started(wave: int) -> void:
	if wave_label_instance and wave_label_instance.has_method("set_wave"):
		wave_label_instance.set_wave(wave)
	# Only hide boss health bar if there's no active boss
	if wave_manager:
		var active_boss: Node3D = wave_manager.current_boss
		if not active_boss or not is_instance_valid(active_boss):
			if boss_health_bar_instance and boss_health_bar_instance.has_method("hide_bar"):
				boss_health_bar_instance.hide_bar()


func _on_wave_finished(_wave: int) -> void:
	pass


func _on_level_up(_level: int) -> void:
	Engine.time_scale = 0.0
	get_tree().paused = true
	if upgrade_menu:
		upgrade_menu.show_menu(player_upgrade_handler, player_instance)


func _on_upgrade_selected(_id: String) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false


func _apply_meta_progression() -> void:
	var meta := get_node_or_null("/root/MetaProgression")
	if not meta:
		return
	if level_system and level_system.has_method("add_luck"):
		var luck_bonus: int = meta.get_bonus_luck()
		if luck_bonus > 0:
			level_system.add_luck(luck_bonus)


func _on_boss_spawned(boss: Node) -> void:
	if boss_health_bar_instance and boss_health_bar_instance.has_method("show_boss"):
		boss_health_bar_instance.show_boss(boss)


func _spawn_score_ui() -> void:
	if score_ui_instance or not score_ui_scene:
		return
	score_ui_instance = score_ui_scene.instantiate()
	if score_ui_instance:
		add_child(score_ui_instance)
		if score_ui_instance.has_method("set_wave_manager"):
			score_ui_instance.set_wave_manager(wave_manager)


func _spawn_hit_flash_overlay() -> void:
	if hit_flash_overlay:
		return
	var layer := CanvasLayer.new()
	layer.name = "HitFlashLayer"
	layer.layer = 150  # Above other UI elements
	add_child(layer)
	
	hit_flash_overlay = ColorRect.new()
	hit_flash_overlay.name = "HitFlash"
	hit_flash_overlay.color = Color(1.0, 0.0, 0.0, 0.0)  # Red, fully transparent initially
	hit_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hit_flash_overlay)
	
	# Connect to player if it exists
	if player_instance and player_instance.has_method("set_hit_flash_overlay"):
		player_instance.set_hit_flash_overlay(hit_flash_overlay)


func _handle_game_over() -> bool:
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system and score_system.has_method("add_score"):
		score_system.add_score(0)
	var leaderboard := get_node_or_null("/root/LeaderboardSingleton")
	if leaderboard and score_system:
		# LeaderboardSingleton already submits to Supabase, so we only call this once
		leaderboard.submit_score("Player", score_system.score)
	
	if ResourceLoader.exists("res://scenes/ui/Leaderboard.tscn"):
		get_tree().change_scene_to_file("res://scenes/ui/Leaderboard.tscn")
		return true
	return false


func _on_name_submitted(player_name: String) -> void:
	# Resume game and submit score with name and upgrades (additive only)
	Engine.time_scale = 1.0
	get_tree().paused = false
	
	var final_score: int = 0
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system:
		final_score = score_system.score
	
	var upgrades_string: String = ""
	var upgrade_tracker := get_node_or_null("/root/UpgradeTracker")
	if upgrade_tracker and upgrade_tracker.has_method("get_upgrades_as_string"):
		upgrades_string = upgrade_tracker.get_upgrades_as_string()
	
	var supabase := get_node_or_null("/root/Supabase")
	if supabase:
		supabase.insert_score(player_name, final_score, upgrades_string, Callable(self, "_on_score_submitted"))
	else:
		# Fallback if Supabase doesn't exist
		_on_score_submitted(OK, 200, PackedStringArray(), PackedByteArray())


func _on_score_submitted(_result: int, _response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	# Score submission completed - transition to leaderboard (additive only)
	if ResourceLoader.exists("res://scenes/ui/Leaderboard.tscn"):
		get_tree().change_scene_to_file("res://scenes/ui/Leaderboard.tscn")
	else:
		get_tree().reload_current_scene()
