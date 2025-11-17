extends Node3D

@export var fire_cooldown := 0.08
@export var damage := 9.0
@export var base_spread_degrees := 4.5
@export var max_spread_degrees := 10.0
@export var spread_increase_per_shot := 0.5
@export var spread_recovery_speed := 6.0
@export var max_range := 70.0
@export var magazine_size := 32
@export var reload_time := 1.3
@export var recoil_kick := Vector3(0.01, 0.02, -0.08)
@export var recoil_random := Vector3(0.01, 0.01, 0.02)
@export var recoil_recovery_speed := 12.0

const SMG_FIRE_SCENE := preload("res://assets/RetroWeaponsPack/Guns/SMG_01/Fbx_Files/Animations/SMG_01_Fire.fbx")
const SMG_RELOAD_SCENE := preload("res://assets/RetroWeaponsPack/Guns/SMG_01/Fbx_Files/Animations/SMG_01_Reload.fbx")
const ANIMATION_LIBRARY_NAME := "weapon"

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var model_node: Node3D = get_node_or_null("Model")

var _cooldown_timer := 0.0
var _is_reloading := false
var _reload_timer := 0.0
var _current_mag := magazine_size
var _flash_timer := 0.0
var _animation_library: AnimationLibrary = null
var _current_spread := base_spread_degrees
var _model_base_transform: Transform3D
var _recoil_offset := Vector3.ZERO

# Upgrade state variables
var _bloom_multiplier := 1.0
var _swap_speed_multiplier := 1.0
var _accuracy_multiplier := 1.0
var _base_reload_time := 1.3
var _reload_time_multiplier := 1.0
var _hyper_spray_enabled := false
var _hyper_spray_multiplier := 0.75
var _stabilizer_enabled := false
var _shredder_enabled := false
var _shredder_amount := 0.05
var _reload_dash_enabled := false
var _homing_enabled := false
var _homing_interval := 15
var _homing_counter := 0
var _bulletstorm_enabled := false
var _bulletstorm_duration := 2.0
var _bulletstorm_timer := 0.0
var _bulletstorm_fire_rate_multiplier := 0.5
var _chain_count := 0  # Number of ricochet bounces (0 = disabled, 1 = 1 bounce = 2 enemies hit, 2 = 2 bounces = 3 enemies hit, etc.)
var _poison_enabled := false
var _ghost_mag_enabled := false
var _ghost_mag_count := 10
var _overdrive_crit_enabled := false


func _ready() -> void:
	muzzle_flash.visible = false
	_current_spread = base_spread_degrees
	if model_node:
		_model_base_transform = model_node.transform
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

	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
	elif _current_mag <= 0:
		_start_reload()

	# Update spread (stabilizer reverses spread increase when moving)
	var player := _find_owner_body()
	var is_moving := false
	if player and player is CharacterBody3D:
		var velocity := (player as CharacterBody3D).velocity
		var speed := Vector3(velocity.x, 0, velocity.z).length()
		is_moving = speed > 0.5
	
	if _stabilizer_enabled and is_moving:
		# Moving decreases spread instead of increasing it
		_current_spread = max(0.5, lerp(_current_spread, base_spread_degrees * 0.7, clamp(spread_recovery_speed * delta, 0.0, 1.0)))
	else:
		_current_spread = lerp(_current_spread, base_spread_degrees * _accuracy_multiplier, clamp(spread_recovery_speed * delta, 0.0, 1.0))
	
	# Update bulletstorm timer (decay when not firing)
	if _bulletstorm_enabled:
		if _bulletstorm_timer > 0.0:
			_bulletstorm_timer = max(0.0, _bulletstorm_timer - delta * 0.5)  # Decay slowly when not firing
	
	_recoil_offset = _recoil_offset.lerp(Vector3.ZERO, clamp(recoil_recovery_speed * delta, 0.0, 1.0))
	_apply_recoil_transform()


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0 or _is_reloading:
		return
	if _current_mag <= 0:
		_start_reload()
		return
	
	# Check ghost magazine (first N bullets cost 0 ammo)
	var use_ammo := true
	if _ghost_mag_enabled and _current_mag > (magazine_size - _ghost_mag_count):
		use_ammo = false
	
	var actual_cooldown := fire_cooldown
	
	# Hyper spray - fire rate boost while sprinting
	var player := _find_owner_body()
	if _hyper_spray_enabled and player and player is CharacterBody3D:
		var velocity := (player as CharacterBody3D).velocity
		var speed := Vector3(velocity.x, 0, velocity.z).length()
		if speed > 8.0:  # Sprinting
			actual_cooldown *= _hyper_spray_multiplier
	
	# Bulletstorm - massive fire rate boost after holding fire
	if _bulletstorm_enabled and _bulletstorm_timer > 0.0:
		actual_cooldown *= _bulletstorm_fire_rate_multiplier
	
	_cooldown_timer = actual_cooldown
	
	if use_ammo:
		_current_mag -= 1
	else:
		# Ghost mag - don't consume ammo but still track for ghost count
		pass
	
	_fire_bullet(camera_transform)
	
	# Update bulletstorm timer (accumulates while firing)
	if _bulletstorm_enabled:
		_bulletstorm_timer = min(_bulletstorm_duration, _bulletstorm_timer + 0.1)  # Accumulate while firing
	
	if _current_mag <= 0 and use_ammo:
		_start_reload()


func _fire_bullet(camera_transform: Transform3D) -> void:
	muzzle_flash.visible = true
	_flash_timer = 0.05
	_play_shot_audio()
	_play_animation("fire")
	var direction := -camera_transform.basis.z
	var spread := _current_spread * _bloom_multiplier  # Apply bloom multiplier
	var yaw := deg_to_rad(randf_range(-spread, spread))
	var pitch := deg_to_rad(randf_range(-spread, spread))
	var adjusted := direction.rotated(camera_transform.basis.y, yaw).rotated(camera_transform.basis.x, pitch).normalized()
	var origin := camera_transform.origin
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + adjusted * max_range
	var state := get_world_3d().direct_space_state
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]
	
	var result := state.intersect_ray(query)
	if result and result.has("collider"):
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			var final_damage := damage
			
			# Annihilator - damage increases with nearby enemies
			if _annihilator_enabled and result.has("position"):
				var hit_position: Vector3 = result.position
				var nearby_count := _count_nearby_enemies(hit_position, 8.0)
				final_damage *= (1.0 + _annihilator_multiplier * nearby_count)
			
			# Armor break
			if _armor_break_enabled:
				var target_id := collider.get_instance_id()
				if not _armor_break_stacks.has(target_id):
					_armor_break_stacks[target_id] = 0
				_armor_break_stacks[target_id] += 1
				var stacks: int = _armor_break_stacks[target_id]
				var armor_break_multiplier: float = 1.0 + (min(stacks, 5) * 0.1)
				final_damage *= armor_break_multiplier
			
			# Momentum shot - damage increases while moving
			var player := _find_owner_body()
			if player and player is CharacterBody3D:
				var velocity := (player as CharacterBody3D).velocity
				var speed := Vector3(velocity.x, 0, velocity.z).length()
				if speed > 0.5:  # Moving
					final_damage *= (1.0 + speed * 0.01)  # Up to 14% bonus at max speed
			
			# Crit system for SMG
			var is_crit := false
			if _crit_chance > 0.0:
				is_crit = randf() < _crit_chance
				if is_crit:
					final_damage *= (2.0 + _crit_damage_multiplier)  # Base 2x + bonus
			
			# Overdrive crit - crit chance increases with movement speed
			if _overdrive_crit_enabled and player and player is CharacterBody3D:
				var velocity := (player as CharacterBody3D).velocity
				var speed := Vector3(velocity.x, 0, velocity.z).length()
				var speed_bonus_crit := (speed / 20.0) * 0.15  # Up to 15% crit at max speed
				if randf() < speed_bonus_crit:
					final_damage *= 2.0
			
			# Apply meta-progression damage bonus
			var meta := get_node_or_null("/root/MetaProgression")
			if meta and meta.has_method("get_bonus_damage_multiplier"):
				final_damage *= meta.get_bonus_damage_multiplier()
			
			# Check if enemy was alive before damage
			var was_alive := true
			if collider.has_method("apply_damage"):  # We know it's an enemy, so it should have health
				if collider.get("health") != null:
					was_alive = collider.health > 0.0
			
			collider.apply_damage(final_damage)
			
			# Overkill check
			if _overkill_enabled and was_alive and result.has("position"):
				call_deferred("_check_overkill", collider, result.position, final_damage * 0.3)
			
			# Explosive rounds - AoE damage
			if _explosive_enabled and result.has("position"):
				_spawn_explosive_aoe(result.position, final_damage * 0.5)
			
			# Apply effects
			if _shredder_enabled and collider.has_method("apply_armor_shred"):
				collider.apply_armor_shred(_shredder_amount)
			
			if _poison_enabled and collider.has_method("apply_poison"):
				collider.apply_poison()
			elif _elemental_enabled:
				# Random element if poison not already enabled
				var element := randi() % 3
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
			
			# Apply slow
			if _slow_amount > 0.0 and collider.has_method("apply_slow"):
				collider.apply_slow(_slow_amount)
			
			# Electric ricochet - bullet ricochets to closest enemy
			if _chain_count > 0 and result.has("position"):
				var hit_position: Vector3 = result.position
				_ricochet_to_closest(collider, hit_position, final_damage, _chain_count)
		
		# Homing microburst
		if _homing_enabled:
			_homing_counter += 1
			if _homing_counter >= _homing_interval:
				_homing_counter = 0
				_fire_homing_shot(origin, direction)
	
	# Update spread (unless stabilizer is active and moving)
	var spread_player := _find_owner_body()
	if not (_stabilizer_enabled and spread_player and spread_player is CharacterBody3D and (spread_player as CharacterBody3D).velocity.length() > 0.5):
		_current_spread = min(max_spread_degrees, _current_spread + spread_increase_per_shot * _bloom_multiplier)
	_add_recoil_impulse()


func _ricochet_to_closest(source_enemy: Node, origin: Vector3, base_damage: float, remaining_bounces: int) -> void:
	if remaining_bounces <= 0:
		return
	
	# Find closest enemy to ricochet to
	var enemies := get_tree().get_nodes_in_group("enemies")
	var hit_enemies := [source_enemy] if source_enemy else []
	var max_ricochet_distance := 15.0
	var best_target: Node = null
	var best_distance := INF
	
	for enemy in enemies:
		if enemy == source_enemy or not is_instance_valid(enemy):
			continue
		# Check if enemy is alive
		var enemy_health = enemy.get("health")
		if enemy_health != null and enemy_health <= 0.0:
			continue
		# Also check if enemy is dying
		var is_dying = enemy.get("dying")
		if is_dying == true:
			continue
		var enemy_pos: Vector3 = enemy.global_transform.origin
		var distance: float = origin.distance_to(enemy_pos)
		if distance <= max_ricochet_distance and distance < best_distance:
			best_target = enemy
			best_distance = distance
	
	# If we found a target, ricochet to it
	if best_target and best_target.has_method("apply_damage"):
		var ricochet_damage := base_damage * 0.7  # Ricochet bullets do 70% damage
		var target_pos: Vector3 = best_target.global_transform.origin
		
		# Apply damage to the ricochet target
		best_target.apply_damage(ricochet_damage)
		
		# Spawn visual effect (sparks) at ricochet hit
		_spawn_ricochet_sparks(origin, target_pos)
		
		# Recursively ricochet again if we have more bounces
		if remaining_bounces > 1:
			_ricochet_to_closest(best_target, target_pos, ricochet_damage, remaining_bounces - 1)


func _spawn_ricochet_sparks(from_pos: Vector3, to_pos: Vector3) -> void:
	# Spawn a spark effect to show the ricochet (electric effect)
	var direction := (to_pos - from_pos).normalized()
	var particles := GPUParticles3D.new()
	particles.amount = 25
	particles.one_shot = true
	particles.lifetime = 0.25
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 8.0
	material.initial_velocity_max = 15.0
	material.direction = direction
	material.color = Color(0.4, 0.8, 1.0, 1.0)  # Electric blue
	particles.process_material = material
	var local_transform := particles.transform
	local_transform.origin = to_pos + direction * 0.1
	particles.transform = local_transform
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func _fire_homing_shot(origin: Vector3, direction: Vector3) -> void:
	# Weak homing shot
	var enemies := get_tree().get_nodes_in_group("enemies")
	var best_target: Node = null
	var best_distance := INF
	
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var to_enemy: Vector3 = enemy.global_transform.origin - origin
		var distance: float = to_enemy.length()
		if distance <= 30.0 and distance < best_distance:
			# Check if enemy is roughly in front
			var dot: float = direction.dot(to_enemy.normalized())
			if dot > 0.3:  # Within 72 degrees
				best_target = enemy
				best_distance = distance
	
	if best_target:
		var to_target: Vector3 = (best_target.global_transform.origin - origin).normalized()
		var query := PhysicsRayQueryParameters3D.new()
		query.from = origin
		query.to = origin + to_target * max_range * 0.8
		var state := get_world_3d().direct_space_state
		var owner_body := _find_owner_body()
		if owner_body:
			query.exclude = [owner_body]
		
		var result := state.intersect_ray(query)
		if result and result.has("collider"):
			var collider: Object = result.collider
			if collider and collider.has_method("apply_damage"):
				collider.apply_damage(damage * 0.5)  # 50% damage homing shot


func _start_reload() -> void:
	if _is_reloading or magazine_size <= 0:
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
	_reload_timer = reload_time
	_notify_reload_indicator(reload_time)
	_play_animation("reload")


func _find_owner_body() -> Node3D:
	var node := get_parent()
	while node and not (node is CharacterBody3D):
		node = node.get_parent()
	return node


func _finish_reload() -> void:
	_is_reloading = false
	_current_mag = magazine_size


func _notify_reload_indicator(duration: float) -> void:
	var indicator := _find_reload_indicator()
	if indicator and indicator.has_method("start_reload"):
		indicator.start_reload(duration)


func _find_reload_indicator() -> Node:
	var tree := get_tree()
	if not tree:
		return null
	var scene := tree.current_scene
	if not scene:
		return null
	return scene.get_node_or_null("ReloadIndicator")


func apply_fire_rate_multiplier(multiplier: float) -> void:
	fire_cooldown = max(0.03, fire_cooldown * multiplier)


func reduce_reload_time(multiplier: float) -> void:
	_reload_time_multiplier *= multiplier


func improve_stability(multiplier: float = 0.85) -> void:
	base_spread_degrees = max(0.5, base_spread_degrees * multiplier)
	_current_spread = min(_current_spread, max_spread_degrees)


func increase_magazine(amount: int = 5) -> void:
	magazine_size = max(1, magazine_size + amount)
	_current_mag = min(magazine_size, _current_mag + amount)


func increase_damage(amount: float = 1.5) -> void:
	damage += amount


# SMG upgrade methods
func reduce_bloom(multiplier: float = 0.8) -> void:
	_bloom_multiplier *= multiplier


func faster_swap(multiplier: float = 0.9) -> void:
	_swap_speed_multiplier *= multiplier


func improve_accuracy(multiplier: float = 0.95) -> void:
	_accuracy_multiplier *= multiplier


func increase_fire_rate(multiplier: float = 0.88) -> void:
	apply_fire_rate_multiplier(multiplier)


func enable_hyper_spray(multiplier: float = 0.75) -> void:
	_hyper_spray_enabled = true
	_hyper_spray_multiplier = multiplier


func enable_stabilizer() -> void:
	_stabilizer_enabled = true


func enable_shredder(amount: float = 0.05) -> void:
	_shredder_enabled = true
	_shredder_amount = amount


func enable_reload_dash() -> void:
	_reload_dash_enabled = true


func enable_homing(interval: int = 15) -> void:
	_homing_enabled = true
	_homing_interval = interval


func enable_bulletstorm(duration: float = 2.0) -> void:
	_bulletstorm_enabled = true
	_bulletstorm_duration = duration


func enable_chain() -> void:
	_chain_count += 1  # Each upgrade adds 1 more bounce


func enable_poison() -> void:
	_poison_enabled = true


func enable_ghost_mag(count: int = 10) -> void:
	_ghost_mag_enabled = true
	_ghost_mag_count = count


func enable_overdrive_crit() -> void:
	_overdrive_crit_enabled = true


# Generic weapon methods (can be called by generic mods)
var _crit_chance := 0.0
var _crit_damage_multiplier := 0.0

func add_crit_chance(amount: float = 0.1) -> void:
	_crit_chance += amount
	# Apply meta-progression crit bonus
	var meta := get_node_or_null("/root/MetaProgression")
	if meta and meta.has_method("get_bonus_crit_chance"):
		_crit_chance += meta.get_bonus_crit_chance()


func boost_crit_damage(amount: float = 0.5) -> void:
	_crit_damage_multiplier += amount


var _elemental_enabled := false

func enable_elemental() -> void:
	_elemental_enabled = true


func enable_lucky_shot(chance: float = 0.05) -> void:
	_crit_chance += chance
	_crit_damage_multiplier += 1.0  # x3 total damage (2x base + 1x bonus)


var _combo_loader_enabled := false

func enable_combo_loader() -> void:
	_combo_loader_enabled = true


var _explosive_enabled := false

func enable_explosive() -> void:
	_explosive_enabled = true


var _slow_amount := 0.0

func enable_slow(amount: float = 0.25) -> void:
	_slow_amount = amount


var _armor_break_enabled := false
var _armor_break_stacks := {}

func enable_armor_break() -> void:
	_armor_break_enabled = true


var _overkill_enabled := false

func enable_overkill() -> void:
	_overkill_enabled = true


var _annihilator_enabled := false
var _annihilator_multiplier := 0.2

func enable_annihilator(multiplier: float = 0.2) -> void:
	_annihilator_enabled = true
	_annihilator_multiplier = multiplier


func manual_reload() -> void:
	_start_reload()


func _get_kill_streak() -> int:
	var game_state := get_node_or_null("/root/GameState")
	if game_state and game_state.has_method("get_kill_streak"):
		return game_state.get_kill_streak()
	return 0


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


func _check_overkill(enemy: Object, hit_position: Vector3, shockwave_damage: float) -> void:
	if not is_instance_valid(enemy):
		_spawn_overkill_shockwave(hit_position, shockwave_damage)
		return
	if enemy.get("health") != null:
		if enemy.health <= 0.0:
			_spawn_overkill_shockwave(hit_position, shockwave_damage)


func _spawn_overkill_shockwave(hit_position: Vector3, shockwave_damage: float) -> void:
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
	particles.global_transform.origin = position
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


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
				var distance_factor: float = 1.0 - (distance / explosion_radius)
				enemy.apply_damage(explosion_damage * distance_factor)
				# Apply fire effect
				if enemy.has_method("apply_fire"):
					enemy.apply_fire()
	
	# Visual effect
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
	particles.global_transform.origin = position
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(func():
		if particles:
			particles.queue_free())


func get_ammo_state() -> Dictionary:
	return {
		"current": _current_mag,
		"max": magazine_size,
		"reloading": _is_reloading
	}


func _play_shot_audio() -> void:
	if shot_audio:
		shot_audio.play()


func _setup_weapon_animations() -> void:
	if not animation_player:
		return
	_load_animation_from_scene(SMG_FIRE_SCENE, "fire")
	_load_animation_from_scene(SMG_RELOAD_SCENE, "reload")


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


func _add_recoil_impulse() -> void:
	var impulse := recoil_kick + Vector3(
		randf_range(-recoil_random.x, recoil_random.x),
		randf_range(0.0, recoil_random.y),
		randf_range(-recoil_random.z, recoil_random.z)
	)
	_recoil_offset += impulse
	_recoil_offset.x = clamp(_recoil_offset.x, -0.25, 0.25)
	_recoil_offset.y = clamp(_recoil_offset.y, -0.25, 0.25)
	_recoil_offset.z = clamp(_recoil_offset.z, -0.5, 0.2)
	_apply_recoil_transform()


func _apply_recoil_transform() -> void:
	if not model_node:
		return
	var local_transform := _model_base_transform
	local_transform.origin = _model_base_transform.origin + _recoil_offset
	model_node.transform = local_transform
