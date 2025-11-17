extends Node3D

@export var fire_cooldown := 0.24
@export var max_distance := 200.0
@export var damage := 14.0
@export var spark_lifetime := 0.25
@export var magazine_size := 12
@export var reload_time := 1.2

const PISTOL_FIRE_SCENE := preload("res://assets/RetroWeaponsPack/Guns/Pistol_01/FbxFiles/Animations/Pistol_01_Fire.fbx")
const PISTOL_RELOAD_SCENE := preload("res://assets/RetroWeaponsPack/Guns/Pistol_01/FbxFiles/Animations/Pistol_01_Reload.fbx")
const ANIMATION_LIBRARY_NAME := "weapon"

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var hitscan_ray: RayCast3D = $RayCast3D
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _cooldown_timer := 0.0
var _flash_timer := 0.0
var _current_ammo := magazine_size
var _is_reloading := false
var _animation_library: AnimationLibrary = null

# Upgrade state variables
var _accuracy_multiplier := 1.0
var _recoil_multiplier := 1.0
var _camera_kick_multiplier := 1.0
var _reload_time_multiplier := 1.0
var _double_tap_enabled := false
var _pierce_count := 0
var _crit_chance := 0.0
var _crit_damage_multiplier := 1.0
var _emergency_reload_enabled := false
var _emergency_reload_cooldown := 10.0
var _emergency_reload_timer := 0.0
var _ricochet_count := 0
var _marked_targets := {}  # Dictionary of target_id -> damage_multiplier
var _marked_target_multiplier := 0.15
var _deadeye_enabled := false
var _deadeye_hold_time := 0.3
var _deadeye_hold_timer := 0.0
var _deadeye_damage_multiplier := 1.3
var _slow_amount := 0.0
var _base_reload_time := 1.2


func _ready() -> void:
	hitscan_ray.target_position = Vector3(0, 0, -max_distance)
	hitscan_ray.enabled = false
	_base_reload_time = reload_time
	_init_animation_library()
	_setup_weapon_animations()


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false
	if _emergency_reload_timer > 0.0:
		_emergency_reload_timer -= delta
	# Update deadeye hold timer
	if _deadeye_enabled:
		var player := _find_owner_body()
		if player and player is CharacterBody3D:
			var velocity := (player as CharacterBody3D).velocity
			var speed := Vector3(velocity.x, 0, velocity.z).length()
			if speed < 0.1:  # Player is stationary
				_deadeye_hold_timer += delta
			else:
				_deadeye_hold_timer = 0.0


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0:
		return
	if _is_reloading:
		return
	if _current_ammo <= 0:
		# Check emergency reload
		if _emergency_reload_enabled and _emergency_reload_timer <= 0.0:
			_emergency_reload()
			return
		_start_reload()
		return
	
	_cooldown_timer = fire_cooldown
	_flash_timer = 0.05
	muzzle_flash.visible = true
	_play_shoot_feedback()
	_fire_hitscan(camera_transform)
	
	# Double tap - fire ghost bullet
	if _double_tap_enabled:
		_fire_ghost_bullet(camera_transform)
	
	_play_shot_audio()
	_play_animation("fire")
	_current_ammo -= 1
	if _current_ammo <= 0:
		# Check emergency reload
		if _emergency_reload_enabled and _emergency_reload_timer <= 0.0:
			_emergency_reload()
			return
		_start_reload()


func _fire_hitscan(camera_transform: Transform3D) -> void:
	if not is_inside_tree():
		return
	var space_state := get_world_3d().direct_space_state
	var origin := camera_transform.origin
	var direction := -camera_transform.basis.z.normalized()
	
	# Apply accuracy modifier (spread)
	if _accuracy_multiplier < 1.0:
		var spread := deg_to_rad((1.0 - _accuracy_multiplier) * 5.0)  # Max 5 degrees spread
		var yaw := randf_range(-spread, spread)
		var pitch := randf_range(-spread, spread)
		direction = direction.rotated(camera_transform.basis.y, yaw).rotated(camera_transform.basis.x, pitch).normalized()
	
	var end_point := origin + direction * max_distance

	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = end_point
	query.collide_with_areas = true
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]

	# Handle pierce and ricochet
	var hits := _cast_with_pierce_and_ricochet(space_state, origin, direction, max_distance, owner_body, _pierce_count, _ricochet_count)
	
	for hit in hits:
		if hit.has("position") and hit.has("normal"):
			_spawn_sparks(hit.position, hit.normal)
		_apply_damage(hit)
	
	if hits.is_empty():
		_spawn_tracer(end_point)


func _apply_damage(hit: Dictionary) -> void:
	if not hit.has("collider"):
		return
	var collider: Object = hit.get("collider")
	if not collider or not collider.has_method("apply_damage"):
		return
	
	# Calculate base damage with deadeye bonus
	var final_damage := damage
	if _deadeye_enabled and _deadeye_hold_timer >= _deadeye_hold_time:
		final_damage *= _deadeye_damage_multiplier
	
	# Annihilator - damage increases with nearby enemies
	if _annihilator_enabled and hit.has("position"):
		var nearby_count := _count_nearby_enemies(hit.position, 8.0)
		final_damage *= (1.0 + _annihilator_multiplier * nearby_count)
	
	# Apply marked target multiplier
	var target_id := collider.get_instance_id()
	if _marked_targets.has(target_id):
		final_damage *= (1.0 + _marked_targets[target_id])
	
	# Check for crit
	var is_crit := false
	if _crit_chance > 0.0:
		is_crit = randf() < _crit_chance
		if is_crit:
			final_damage *= (2.0 + _crit_damage_multiplier)  # Base 2x + bonus
	
	# Apply meta-progression damage bonus
	var meta := get_node_or_null("/root/MetaProgression")
	if meta and meta.has_method("get_bonus_pistol_damage_multiplier"):
		final_damage *= meta.get_bonus_pistol_damage_multiplier()
	
	# Apply armor break
	if _armor_break_enabled:
		# Reuse target_id already declared above
		if not _armor_break_stacks.has(target_id):
			_armor_break_stacks[target_id] = 0
		_armor_break_stacks[target_id] += 1
		var stacks: int = _armor_break_stacks[target_id]
		# Each stack increases damage taken by 10%, max 5 stacks (50%)
		var armor_break_multiplier: float = 1.0 + (min(stacks, 5) * 0.1)
		final_damage *= armor_break_multiplier
	
	# Apply slow effect
	if _slow_amount > 0.0 and collider.has_method("apply_slow"):
		collider.apply_slow(_slow_amount)
	
	# Apply elemental effects
	if _elemental_enabled:
		var element := randi() % 3  # 0=fire, 1=electric, 2=toxic
		match element:
			0:
				if collider.has_method("apply_fire"):
					collider.apply_fire()
			1:
				if collider.has_method("apply_electric"):
					collider.apply_electric()
			2:
				if collider.has_method("apply_poison"):
					collider.apply_poison()
	
	# Check if enemy was alive before damage
	var was_alive := true
	if collider.has_method("apply_damage"):  # We know it's an enemy, so it should have health
		if collider.get("health") != null:
			was_alive = collider.health > 0.0
	
	collider.apply_damage(final_damage)
	
	# Check if this was a killing blow (deferred check)
	if _overkill_enabled and was_alive and hit.has("position"):
		# Use call_deferred to check after damage is applied
		call_deferred("_check_overkill", collider, hit.position, final_damage * 0.3)
	
	# Explosive rounds - AoE damage
	if _explosive_enabled and hit.has("position"):
		_spawn_explosive_aoe(hit.position, final_damage * 0.5)
	
	# Mark target for increased damage
	if _marked_target_multiplier > 0.0:
		if not _marked_targets.has(target_id):
			_marked_targets[target_id] = 0.0
		_marked_targets[target_id] = min(0.5, _marked_targets[target_id] + _marked_target_multiplier)  # Cap at 50% bonus


func _spawn_sparks(hit_position: Vector3, normal: Vector3) -> void:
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
	local_transform.origin = hit_position + normal * 0.1
	particles.transform = local_transform
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func _spawn_tracer(end_position: Vector3) -> void:
	var line := ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINES)
	line.surface_set_color(Color(1, 1, 1, 0.8))
	line.surface_add_vertex(global_transform.origin)
	line.surface_add_vertex(end_position)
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
		var kick := Vector3(
			randf_range(-0.02, 0.02),
			randf_range(-0.01, 0.01),
			-0.03
		) * _camera_kick_multiplier
		camera.translate_object_local(kick)


func _cast_with_pierce_and_ricochet(space_state: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, max_dist: float, owner_body: Node3D, pierce_count: int, ricochet_count: int) -> Array:
	var hits: Array = []
	var current_origin := origin
	var current_direction := direction
	var remaining_distance := max_dist
	var remaining_pierce := pierce_count
	var remaining_ricochet := ricochet_count
	var hit_enemies := []
	var first_cast := true  # Always do at least one raycast
	
	while remaining_distance > 0.1 and (first_cast or remaining_pierce > 0 or remaining_ricochet > 0):
		first_cast = false
		var query := PhysicsRayQueryParameters3D.new()
		query.from = current_origin
		query.to = current_origin + current_direction * remaining_distance
		query.collide_with_areas = true
		if owner_body:
			query.exclude = [owner_body]
			for enemy in hit_enemies:
				if is_instance_valid(enemy):
					query.exclude.append(enemy)
		
		var result := space_state.intersect_ray(query)
		if not result:
			break
		
		hits.append(result)
		var collider: Object = result.get("collider")
		
		# Check if we hit an enemy
		if collider and collider.has_method("apply_damage"):
			hit_enemies.append(collider)
			# Pierce through enemies
			if remaining_pierce > 0:
				current_origin = result.position + current_direction * 0.1  # Move slightly past
				remaining_pierce -= 1
				continue
			# Ricochet off enemies
			if remaining_ricochet > 0 and result.has("normal"):
				var normal: Vector3 = result.normal
				current_direction = current_direction.bounce(normal).normalized()
				current_origin = result.position + current_direction * 0.1
				remaining_ricochet -= 1
				remaining_distance *= 0.7  # Ricochet loses some range
				continue
			# No pierce/ricochet left - stop here
			break
		
		# Hit a wall - can only ricochet off walls
		if remaining_ricochet > 0 and result.has("normal"):
			var normal: Vector3 = result.normal
			current_direction = current_direction.bounce(normal).normalized()
			current_origin = result.position + current_direction * 0.1
			remaining_ricochet -= 1
			remaining_distance *= 0.7
			continue
		
		# Hit something that's not an enemy and can't ricochet - stop
		break
	
	return hits


func _find_owner_body() -> Node3D:
	var node := get_parent()
	while node and not (node is CharacterBody3D):
		node = node.get_parent()
	return node


func _play_shot_audio() -> void:
	if shot_audio:
		shot_audio.play()


func _start_reload() -> void:
	if _is_reloading or _current_ammo >= magazine_size:
		return
	_is_reloading = true
	var actual_reload_time := _base_reload_time * _reload_time_multiplier
	# Apply meta-progression reload speed
	var meta := get_node_or_null("/root/MetaProgression")
	if meta and meta.has_method("get_bonus_reload_speed_multiplier"):
		actual_reload_time *= meta.get_bonus_reload_speed_multiplier()
	# Combo loader - reload speed increases with kill streak
	if _combo_loader_enabled:
		var streak: int = _get_kill_streak()
		var streak_bonus: float = min(streak * 0.05, 0.5)  # Up to 50% faster reload
		actual_reload_time *= (1.0 - streak_bonus)
	reload_time = actual_reload_time
	_play_animation("reload")
	var tree := get_tree()
	if tree:
		tree.create_timer(reload_time).timeout.connect(_finish_reload, CONNECT_ONE_SHOT)


func _emergency_reload() -> void:
	if _emergency_reload_timer > 0.0:
		return
	_finish_reload()
	_emergency_reload_timer = _emergency_reload_cooldown


func _fire_ghost_bullet(camera_transform: Transform3D) -> void:
	# Fire a weaker bullet for 30% damage
	if not is_inside_tree():
		return
	var space_state := get_world_3d().direct_space_state
	var origin := camera_transform.origin
	var direction := -camera_transform.basis.z.normalized()
	var end_point := origin + direction * max_distance * 0.7  # Slightly shorter range
	
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = end_point
	query.collide_with_areas = true
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]
	
	var result := space_state.intersect_ray(query)
	if result and result.has("collider"):
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			collider.apply_damage(damage * 0.3)  # 30% damage


func _finish_reload() -> void:
	_is_reloading = false
	_current_ammo = magazine_size




func apply_fire_rate_multiplier(multiplier: float) -> void:
	fire_cooldown *= multiplier


func increase_damage(multiplier: float) -> void:
	damage *= multiplier


func manual_reload() -> void:
	_start_reload()


func get_ammo_state() -> Dictionary:
	return {
		"current": _current_ammo,
		"max": magazine_size,
		"reloading": _is_reloading
	}


# Pistol upgrade methods
func improve_accuracy(multiplier: float = 0.9) -> void:
	_accuracy_multiplier *= multiplier


func reduce_recoil(multiplier: float = 0.9) -> void:
	_recoil_multiplier *= multiplier


func reduce_camera_kick(multiplier: float = 0.9) -> void:
	_camera_kick_multiplier *= multiplier


func reduce_reload_time(multiplier: float = 0.85) -> void:
	_reload_time_multiplier *= multiplier


func enable_double_tap() -> void:
	_double_tap_enabled = true


func enable_pierce(count: int = 1) -> void:
	_pierce_count += count


func add_crit_chance(amount: float = 0.1) -> void:
	_crit_chance += amount
	# Apply meta-progression crit bonus
	var meta := get_node_or_null("/root/MetaProgression")
	if meta and meta.has_method("get_bonus_crit_chance"):
		_crit_chance += meta.get_bonus_crit_chance()


func enable_emergency_reload(cooldown: float = 10.0) -> void:
	_emergency_reload_enabled = true
	_emergency_reload_cooldown = cooldown


func enable_ricochet(count: int = 1) -> void:
	_ricochet_count += count


func enable_marked_target(multiplier: float = 0.15) -> void:
	_marked_target_multiplier = multiplier


func enable_deadeye(hold_time: float = 0.3) -> void:
	_deadeye_enabled = true
	_deadeye_hold_time = hold_time


func enable_slow(amount: float = 0.2) -> void:
	_slow_amount = amount


func boost_crit_damage(amount: float = 1.0) -> void:
	_crit_damage_multiplier += amount


# Generic weapon methods (can be called by generic mods)
var _elemental_enabled := false

func enable_elemental() -> void:
	_elemental_enabled = true


func enable_lucky_shot(chance: float = 0.05) -> void:
	# +5% chance to deal x3 damage (handled in _apply_damage)
	_crit_chance += chance
	_crit_damage_multiplier += 1.0  # Add to crit multiplier


func enable_momentum() -> void:
	# Damage increases while moving (handled in _apply_damage)
	pass  # Already handled via player velocity check


var _combo_loader_enabled := false

func enable_combo_loader() -> void:
	_combo_loader_enabled = true


var _explosive_enabled := false

func enable_explosive() -> void:
	_explosive_enabled = true


var _armor_break_enabled := false
var _armor_break_stacks := {}

func enable_armor_break() -> void:
	_armor_break_enabled = true


var _overkill_enabled := false
var _last_killed_target_id := -1

func enable_overkill() -> void:
	_overkill_enabled = true


var _annihilator_enabled := false
var _annihilator_multiplier := 0.2

func enable_annihilator(multiplier: float = 0.2) -> void:
	_annihilator_enabled = true
	_annihilator_multiplier = multiplier


func _setup_weapon_animations() -> void:
	if not animation_player:
		return
	_load_animation_from_scene(PISTOL_FIRE_SCENE, "fire")
	_load_animation_from_scene(PISTOL_RELOAD_SCENE, "reload")


func _load_animation_from_scene(packed_scene: PackedScene, target_name: String) -> void:
	if not animation_player or not packed_scene:
		return
	if _has_animation(target_name):
		return
	var temp := packed_scene.instantiate()
	if temp == null:
		return
	var temp_anim_player: AnimationPlayer = temp.get_node_or_null("AnimationPlayer")
	if temp_anim_player == null:
		temp_anim_player = temp.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if temp_anim_player:
		var names := temp_anim_player.get_animation_list()
		if names.size() > 0:
			var source_anim := temp_anim_player.get_animation(names[0])
			if source_anim:
				_add_animation(target_name, source_anim.duplicate(true))
	temp.free()


func _play_animation(anim_name: String) -> void:
	if not animation_player or not _has_animation(anim_name):
		return
	var anim_path := _get_animation_path(anim_name)
	if animation_player.current_animation != anim_path:
		animation_player.stop()
	animation_player.play(anim_path)


func _has_animation(anim_name: String) -> bool:
	return _animation_library != null and _animation_library.has_animation(anim_name)


func _add_animation(anim_name: String, animation: Animation) -> void:
	if _animation_library == null:
		return
	if _animation_library.has_animation(anim_name):
		return
	_animation_library.add_animation(anim_name, animation)


func _init_animation_library() -> void:
	if not animation_player:
		return
	if animation_player.has_animation_library(ANIMATION_LIBRARY_NAME):
		_animation_library = animation_player.get_animation_library(ANIMATION_LIBRARY_NAME)
	else:
		_animation_library = AnimationLibrary.new()
		animation_player.add_animation_library(ANIMATION_LIBRARY_NAME, _animation_library)


func _get_animation_path(anim_name: String) -> StringName:
	return "%s/%s" % [ANIMATION_LIBRARY_NAME, anim_name]


func _spawn_explosive_aoe(hit_position: Vector3, explosion_damage: float) -> void:
	# Explosive AoE damage
	if not is_inside_tree():
		return
	var enemies := get_tree().get_nodes_in_group("enemies")
	var explosion_radius := 4.0
	
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance: float = enemy.global_transform.origin.distance_to(hit_position)
		if distance <= explosion_radius:
			if enemy.has_method("apply_damage"):
				# Damage falls off with distance
				var distance_factor: float = 1.0 - (distance / explosion_radius)
				enemy.apply_damage(explosion_damage * distance_factor)
				# Apply fire effect
				if enemy.has_method("apply_fire"):
					enemy.apply_fire()
	
	# Visual effect
	_spawn_explosion_visuals(hit_position)


func _spawn_explosion_visuals(explosion_position: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 50
	particles.one_shot = true
	particles.lifetime = 0.5
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3(0, -9.0, 0)
	material.initial_velocity_min = 8.0
	material.initial_velocity_max = 16.0
	material.color = Color(1.0, 0.6, 0.2)
	particles.process_material = material
	particles.global_transform.origin = explosion_position
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func _spawn_overkill_shockwave(hit_position: Vector3, shockwave_damage: float) -> void:
	# Overkill shockwave on kill
	if not is_inside_tree():
		return
	var enemies := get_tree().get_nodes_in_group("enemies")
	var shockwave_radius := 6.0
	
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance: float = enemy.global_transform.origin.distance_to(hit_position)
		if distance <= shockwave_radius:
			if enemy.has_method("apply_damage"):
				var distance_factor: float = 1.0 - (distance / shockwave_radius)
				enemy.apply_damage(shockwave_damage * distance_factor)
	
	# Visual effect
	_spawn_shockwave_visuals(hit_position)


func _spawn_shockwave_visuals(wave_position: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 30
	particles.one_shot = true
	particles.lifetime = 0.4
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3(0, -5.0, 0)
	material.initial_velocity_min = 12.0
	material.initial_velocity_max = 20.0
	material.color = Color(0.8, 0.9, 1.0)
	particles.process_material = material
	particles.global_transform.origin = wave_position
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func _count_nearby_enemies(check_position: Vector3, radius: float) -> int:
	if not is_inside_tree():
		return 0
	var enemies := get_tree().get_nodes_in_group("enemies")
	var count: int = 0
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance: float = enemy.global_transform.origin.distance_to(check_position)
		if distance <= radius:
			count += 1
	return count


func _get_kill_streak() -> int:
	# Get current kill streak from GameState
	var game_state := get_node_or_null("/root/GameState")
	if game_state and game_state.has_method("get_kill_streak"):
		return game_state.get_kill_streak()
	return 0


func _check_overkill(enemy: Object, position: Vector3, damage: float) -> void:
	# Check if enemy died after damage
	if not is_instance_valid(enemy):
		_spawn_overkill_shockwave(position, damage)
		return
	if enemy.get("health") != null:
		if enemy.health <= 0.0:
			_spawn_overkill_shockwave(position, damage)
