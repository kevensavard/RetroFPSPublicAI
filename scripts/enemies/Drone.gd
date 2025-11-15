extends CharacterBody3D

const XP_ORB_SCENE: PackedScene = preload("res://scenes/core/XPOrb.tscn")
const SHARD_SCENE: PackedScene = preload("res://scenes/pickups/ShardPickup.tscn")

@export var move_speed := 6.0
@export var acceleration := 8.0
@export var melee_range := 1.5
@export var melee_damage := 20.0
@export var attack_cooldown := 1.0
@export var max_health := 35.0
@export var vertical_speed := 5.0
@export var vertical_acceleration := 6.0
@export var hover_offset := 1.2
@export var hover_bob_amplitude := 0.3
@export var hover_bob_frequency := 2.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var mesh: Node3D = _find_mesh_node()
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController

var health := 0.0
var target: Node3D = null
var attack_timer := 0.0
var bob_time: float = 0.0
const DAMAGE_LABEL_SCENE := preload("res://scenes/ui/DamageText3D.tscn")


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	nav_agent.path_desired_distance = 0.5
	nav_agent.target_desired_distance = 0.1


func _physics_process(delta: float) -> void:
	bob_time += delta
	if not target or not is_instance_valid(target):
		target = _find_player()
		if not target:
			return

	var target_position := target.global_transform.origin
	var desired_horizontal := (target_position - global_transform.origin)
	desired_horizontal.y = 0.0
	if desired_horizontal.length() > 0.1:
		desired_horizontal = desired_horizontal.normalized()
	var desired_velocity := desired_horizontal * move_speed
	velocity.x = lerp(velocity.x, desired_velocity.x, acceleration * delta)
	velocity.z = lerp(velocity.z, desired_velocity.z, acceleration * delta)

	var bob := sin(bob_time * hover_bob_frequency) * hover_bob_amplitude
	var desired_height := target_position.y + hover_offset + bob
	var height_diff := desired_height - global_transform.origin.y
	var clamped_vertical: float = clamp(height_diff, -vertical_speed, vertical_speed)
	velocity.y = lerp(velocity.y, clamped_vertical, vertical_acceleration * delta)

	move_and_slide()
	_rotate_mesh_toward_velocity(delta)

	if attack_timer > 0.0:
		attack_timer -= delta

	if _distance_to_target() <= melee_range and attack_timer <= 0.0:
		attack_timer = attack_cooldown
		_perform_attack()


func _distance_to_target() -> float:
	if not target:
		return INF
	return global_transform.origin.distance_to(target.global_transform.origin)


func _perform_attack() -> void:
	if target and target.has_method("apply_damage"):
		target.apply_damage(melee_damage)


func apply_damage(amount: float) -> void:
	health -= amount
	_spawn_damage_text(amount)
	if health <= 0.0:
		_die()


func _die() -> void:
	_spawn_explosion()
	if game_state:
		game_state.register_kill(5)
	_spawn_xp_orb()
	_maybe_drop_shard()
	queue_free()


func _spawn_explosion() -> void:
	var particles := GPUParticles3D.new()
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 8.0
	material.initial_velocity_max = 14.0
	material.color = Color(1, 0.2, 0.2)
	particles.amount = 35
	particles.one_shot = true
	particles.lifetime = 0.4
	particles.process_material = material
	var particles_transform := particles.transform
	particles_transform.origin = global_transform.origin
	particles.transform = particles_transform
	get_tree().current_scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


func _find_player() -> Node3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	return null


func _spawn_damage_text(amount: float) -> void:
	var layers := get_tree().get_nodes_in_group("damage_text_layer")
	if layers.is_empty():
		return
	var layer := layers[0]
	if layer and layer.has_method("show_damage"):
		layer.show_damage(amount, global_transform.origin + Vector3(0, 1.2, 0))


func _spawn_xp_orb() -> void:
	var scene := get_tree().current_scene
	if not scene:
		scene = get_tree().root
	if not scene:
		return
	var orb: Area3D = XP_ORB_SCENE.instantiate()
	var spawn_transform := orb.transform
	spawn_transform.origin = global_transform.origin
	orb.transform = spawn_transform
	scene.add_child(orb)


func _maybe_drop_shard() -> void:
	if not SHARD_SCENE:
		return
	var drop_chance := 0.3
	var level_system := get_node_or_null("/root/LevelSystem")
	if level_system and "luck" in level_system:
		drop_chance += float(level_system.luck) * 0.005
	if randf() > clamp(drop_chance, 0.0, 0.95):
		return
	var shard: Area3D = SHARD_SCENE.instantiate()
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	if parent:
		parent.add_child(shard)
		var shard_transform := shard.global_transform
		shard_transform.origin = global_transform.origin
		shard.global_transform = shard_transform


func _rotate_mesh_toward_velocity(delta: float) -> void:
	if not mesh:
		return
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal_velocity.length() < 0.1:
		return
	var desired_angle := atan2(horizontal_velocity.x, horizontal_velocity.z)
	var current_rotation := mesh.rotation
	current_rotation.y = lerp_angle(current_rotation.y, desired_angle, delta * 6.0)
	mesh.rotation = current_rotation


func _find_mesh_node() -> Node3D:
	if has_node("MeshInstance3D"):
		return get_node("MeshInstance3D") as Node3D
	if has_node("Model"):
		return get_node("Model") as Node3D
	return null
