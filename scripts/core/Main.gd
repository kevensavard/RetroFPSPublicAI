extends Node

@export var arena_scene: PackedScene = preload("res://scenes/arena/Arena.tscn")
@export var player_scene: PackedScene = preload("res://scenes/player/Player.tscn")
@export var crosshair_scene: PackedScene = preload("res://scenes/ui/Crosshair.tscn")
@export var pause_menu_scene: PackedScene = preload("res://scenes/ui/PauseMenu.tscn")
@export var boss_health_bar_scene: PackedScene = preload("res://scenes/ui/BossHealthBar.tscn")
var arena_instance: Node3D
var player_instance: CharacterBody3D
var spawner: Node3D
var crosshair_instance: CanvasLayer
var pause_menu_instance: CanvasLayer
var boss_health_bar_instance: CanvasLayer
var player_upgrade_handler: Node
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController
@onready var level_system: Node = get_node("/root/LevelSystem")
@onready var wave_manager: Node3D = $WaveManager
@onready var wave_label_instance: CanvasLayer = $WaveLabel
@onready var upgrade_menu: CanvasLayer = $UpgradeMenu


func _ready() -> void:
	randomize()
	if level_system and level_system.has_method("reset"):
		level_system.reset()
		_apply_meta_progression()
	instantiate_arena()
	spawn_player()
	_spawn_crosshair()
	_spawn_pause_menu()
	_spawn_boss_health_bar()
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
	get_tree().reload_current_scene()


func _on_wave_started(wave: int) -> void:
	if wave_label_instance and wave_label_instance.has_method("set_wave"):
		wave_label_instance.set_wave(wave)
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
