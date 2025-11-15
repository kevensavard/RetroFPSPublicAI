extends CharacterBody3D

signal health_changed(current: float, max: float)
signal died

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/BossProjectile.tscn")
const XP_ORB_SCENE: PackedScene = preload("res://scenes/core/XPOrb.tscn")
const SHARD_SCENE: PackedScene = preload("res://scenes/pickups/ShardPickup.tscn")

@export var max_health := 600.0
@export var move_speed := 4.0
@export var acceleration := 4.0
@export var keep_distance := 14.0
@export var attack_cooldown := 2.5
@export var projectile_damage := 25.0
@export var projectile_speed := 14.0
@export var xp_orb_drop := 12

@onready var mesh: Node3D = $Model

var health := 0.0
var player: CharacterBody3D
var attack_timer := 0.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health = max_health
	health_changed.emit(health, max_health)
	player = _find_player()


func _physics_process(delta: float) -> void:
	if not player or not is_instance_valid(player):
		player = _find_player()
		return

	attack_timer -= delta
	_move_logic(delta)
	move_and_slide()

	if attack_timer <= 0.0:
		attack_timer = attack_cooldown
		_fire_projectile()


func _move_logic(delta: float) -> void:
	var to_player := player.global_transform.origin - global_transform.origin
	var horizontal := to_player
	horizontal.y = 0.0
	var distance := horizontal.length()

	var desired_dir := Vector3.ZERO
	if distance > keep_distance + 2.0:
		desired_dir = horizontal.normalized()
	elif distance < keep_distance - 2.0:
		desired_dir = -horizontal.normalized()

	var desired_velocity := desired_dir * move_speed
	velocity.x = lerp(velocity.x, desired_velocity.x, acceleration * delta)
	velocity.z = lerp(velocity.z, desired_velocity.z, acceleration * delta)

	var hover_height := player.global_transform.origin.y + 4.0
	var height_diff := hover_height - global_transform.origin.y
	velocity.y = lerp(velocity.y, clamp(height_diff, -3.0, 3.0), delta * 2.0)

	_rotate_toward_player(delta)


func _rotate_toward_player(delta: float) -> void:
	if not player:
		return
	var to_player := player.global_transform.origin - global_transform.origin
	to_player.y = 0.0
	if to_player.length() < 0.01:
		return
	var desired_angle := atan2(to_player.x, to_player.z)
	rotation.y = lerp_angle(rotation.y, desired_angle, delta * 3.0)
	if mesh:
		mesh.rotation.y = rotation.y


func _fire_projectile() -> void:
	if not player:
		return
	var projectile = PROJECTILE_SCENE.instantiate()
	var start_pos := global_transform.origin + Vector3(0, 2.5, 0)
	if projectile.has_method("launch"):
		projectile.launch(start_pos, player.global_transform.origin)
	projectile.set("speed", projectile_speed)
	projectile.set("damage", projectile_damage)
	get_tree().current_scene.add_child(projectile)


func apply_damage(amount: float) -> void:
	health -= amount
	health_changed.emit(max(health, 0.0), max_health)
	if health <= 0.0:
		_die()


func _die() -> void:
	died.emit()
	_spawn_xp()
	queue_free()


func _spawn_xp() -> void:
	if not XP_ORB_SCENE:
		return
	var parent := get_tree().current_scene
	if not parent:
		parent = get_tree().root
	if not parent:
		return
	for i in range(xp_orb_drop):
		var orb: Area3D = XP_ORB_SCENE.instantiate()
		parent.add_child(orb)
		var orb_transform := orb.global_transform
		orb_transform.origin = global_transform.origin + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1))
		orb.global_transform = orb_transform
	_spawn_shards(parent)


func _spawn_shards(parent: Node) -> void:
	if not SHARD_SCENE:
		return
	for i in range(6):
		var shard: Area3D = SHARD_SCENE.instantiate()
		parent.add_child(shard)
		var shard_transform := shard.global_transform
		shard_transform.origin = global_transform.origin + Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 0.5), randf_range(-1.5, 1.5))
		shard.global_transform = shard_transform
		if shard.has_variable("shard_amount"):
			shard.shard_amount = 2


func _find_player() -> CharacterBody3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0]
