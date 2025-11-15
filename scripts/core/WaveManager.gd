extends Node3D

signal wave_started(wave: int)
signal wave_finished(wave: int)
signal boss_spawned(boss: Node)

@export var drone_scene: PackedScene = preload("res://scenes/enemies/Drone.tscn")
@export var boss_scene: PackedScene = preload("res://scenes/enemies/Boss.tscn")
@export var drones_per_wave := 2
@export var spawn_stagger := 0.3
@export var speed_scalar := 0.05
@export var boss_wave_interval := 5

var current_wave := 1
var active_drones: Array[Node3D] = []
var spawn_points: Array[Marker3D] = []
var spawning_wave := false
var current_boss: Node3D = null

@onready var spawn_root: Node3D = $SpawnPoints


func _ready() -> void:
	randomize()
	_collect_spawn_points()
	call_deferred("start_wave", current_wave)


func _collect_spawn_points() -> void:
	spawn_points.clear()
	if not spawn_root:
		return
	for child in spawn_root.get_children():
		if child is Marker3D:
			spawn_points.append(child)


func start_wave(wave: int) -> void:
	if spawn_points.is_empty():
		push_warning("No spawn points found for WaveManager.")
		return
	current_wave = wave
	active_drones.clear()
	wave_started.emit(current_wave)
	if _is_boss_wave(current_wave):
		_spawn_boss_wave()
	else:
		spawning_wave = true
		_spawn_wave_sequence(current_wave * drones_per_wave)


func _spawn_wave_sequence(total: int) -> void:
	spawn_points.shuffle()
	call_deferred("_spawn_wave_sequence_async", total)


func _spawn_wave_sequence_async(spawn_count: int) -> void:
	for i in range(spawn_count):
		if not is_inside_tree():
			return
		var tree := get_tree()
		if not tree:
			return
		if not spawning_wave:
			return
		_spawn_drone()
		var timer := tree.create_timer(spawn_stagger)
		await timer.timeout
	spawning_wave = false
	_check_wave_complete()


func _spawn_drone() -> void:
	if not is_inside_tree():
		return
	if spawn_points.is_empty() or not drone_scene:
		return
	var spawn_point := spawn_points[randi() % spawn_points.size()]
	if not spawn_point.is_inside_tree():
		return
	var drone: CharacterBody3D = drone_scene.instantiate()
	var transform := drone.transform
	transform.origin = spawn_point.global_transform.origin
	drone.transform = transform
	var multiplier := 1.0 + (current_wave - 1) * speed_scalar
	drone.move_speed *= multiplier
	active_drones.append(drone)
	var tree := get_tree()
	if not tree:
		return
	var parent := tree.current_scene
	if not parent:
		parent = tree.root
	if not parent:
		parent = self
	parent.add_child(drone)
	drone.tree_exited.connect(func():
		active_drones.erase(drone)
		_check_wave_complete())


func _check_wave_complete() -> void:
	if spawning_wave:
		return
	if current_boss:
		return
	if active_drones.is_empty():
		_complete_wave()


func _is_boss_wave(wave: int) -> bool:
	return wave > 1 and boss_wave_interval > 0 and ((wave - 1) % boss_wave_interval) == 0


func _spawn_boss_wave() -> void:
	if not boss_scene:
		push_warning("Boss scene not set; spawning regular wave instead.")
		spawning_wave = true
		_spawn_wave_sequence(current_wave * drones_per_wave)
		return
	var boss: Node3D = boss_scene.instantiate()
	var spawn_position := _get_boss_spawn_position()
	var transform := boss.transform
	transform.origin = spawn_position
	boss.transform = transform
	current_boss = boss
	var tree := get_tree()
	var parent := tree.current_scene if tree and tree.current_scene else self
	parent.add_child(boss)
	if boss.has_signal("died"):
		boss.connect("died", Callable(self, "_on_boss_died"))
	boss_spawned.emit(boss)


func _get_boss_spawn_position() -> Vector3:
	if spawn_points.is_empty():
		return global_transform.origin
	var reference := spawn_points[randi() % spawn_points.size()]
	return reference.global_transform.origin


func _on_boss_died() -> void:
	current_boss = null
	_complete_wave()


func _complete_wave() -> void:
	wave_finished.emit(current_wave)
	var tree := get_tree()
	if tree:
		tree.create_timer(2.0).timeout.connect(func():
			start_wave(current_wave + 1))


func stop_waves() -> void:
	spawning_wave = false
	for drone in active_drones:
		if is_instance_valid(drone):
			drone.queue_free()
	active_drones.clear()
	if current_boss and is_instance_valid(current_boss):
		current_boss.queue_free()
	current_boss = null
