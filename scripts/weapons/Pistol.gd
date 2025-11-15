extends Node3D

@export var fire_cooldown := 0.24
@export var max_distance := 200.0
@export var damage := 20.0
@export var spark_lifetime := 0.25

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var hitscan_ray: RayCast3D = $RayCast3D
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio

var _cooldown_timer := 0.0
var _flash_timer := 0.0


func _ready() -> void:
	hitscan_ray.target_position = Vector3(0, 0, -max_distance)
	hitscan_ray.enabled = false


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0:
		return
	_cooldown_timer = fire_cooldown
	_flash_timer = 0.05
	muzzle_flash.visible = true
	_play_shoot_feedback()
	_fire_hitscan(camera_transform)
	_play_shot_audio()


func _fire_hitscan(camera_transform: Transform3D) -> void:
	if not is_inside_tree():
		return
	var space_state := get_world_3d().direct_space_state
	var origin := camera_transform.origin
	var direction := -camera_transform.basis.z.normalized()
	var end_point := origin + direction * max_distance

	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = end_point
	query.collide_with_areas = true
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]

	var result := space_state.intersect_ray(query)
	if result:
		_spawn_sparks(result.position, result.normal)
		_apply_damage(result)
	else:
		_spawn_tracer(end_point)


func _apply_damage(hit: Dictionary) -> void:
	if not hit.has("collider"):
		return
	var collider: Object = hit.get("collider")
	if collider and collider.has_method("apply_damage"):
		collider.apply_damage(damage)


func _spawn_sparks(position: Vector3, normal: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 20
	particles.one_shot = true
	particles.lifetime = spark_lifetime
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 10.0
	material.initial_velocity_max = 18.0
	material.direction = normal
	material.color = Color(1, 1, 1)
	particles.process_material = material
	var local_transform := particles.transform
	local_transform.origin = position + normal * 0.1
	particles.transform = local_transform
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func _spawn_tracer(position: Vector3) -> void:
	var line := ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINES)
	line.surface_set_color(Color(1, 1, 1, 0.8))
	line.surface_add_vertex(global_transform.origin)
	line.surface_add_vertex(position)
	line.surface_end()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = line
	mesh_instance.visible = true
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(mesh_instance)
	get_tree().create_timer(0.1).timeout.connect(func():
		if mesh_instance:
			mesh_instance.queue_free())


func _play_shoot_feedback() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		camera.translate_object_local(Vector3(
			randf_range(-0.02, 0.02),
			randf_range(-0.01, 0.01),
			-0.03
		))


func _find_owner_body() -> Node3D:
	var node := get_parent()
	while node and not (node is CharacterBody3D):
		node = node.get_parent()
	return node


func _play_shot_audio() -> void:
	if shot_audio:
		shot_audio.play()


func apply_fire_rate_multiplier(multiplier: float) -> void:
	fire_cooldown *= multiplier


func increase_damage(multiplier: float) -> void:
	damage *= multiplier


func manual_reload() -> void:
	pass


func get_ammo_state() -> Dictionary:
	return {"current": -1, "max": -1, "reloading": false}
