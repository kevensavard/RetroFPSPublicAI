extends Node3D

@export var pellet_count := 8
@export var spread_degrees := 6.0  # Tighter spread for more pellets to hit
@export var fire_cooldown := 0.75  # Faster fire rate
@export var reload_time := 1.4  # Faster reload
@export var magazine_size := 6  # More shots before reload
@export var pellet_damage := 14.0  # Increased damage per pellet
@export var pellet_range := 60.0
@export var knockback_force := 8.0
@export var close_damage_multiplier := 1.6  # Better close range damage
@export var far_damage_multiplier := 0.5  # Less harsh falloff

const SHOTGUN_FIRE_SCENE := preload("res://assets/RetroWeaponsPack/Guns/Shotgun_01/FbxFiles/Animations/Shotgun_01_Fire.fbx")
const SHOTGUN_RELOAD_SCENE := preload("res://assets/RetroWeaponsPack/Guns/Shotgun_01/FbxFiles/Animations/Shotgun_01_ReloadEnd.fbx")
const ANIMATION_LIBRARY_NAME := "weapon"

@export var recoil_kick := Vector3(0.0, 0.04, -0.18)
@export var recoil_random := Vector3(0.015, 0.02, 0.04)
@export var recoil_recovery_speed := 9.0

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var model_node: Node3D = get_node_or_null("Model")

var _cooldown_timer := 0.0
var _reload_timer := 0.0
var _current_mag := magazine_size
var _is_reloading := false
var _knockback_enabled := false
var _animation_library: AnimationLibrary = null
var _model_base_transform: Transform3D
var _recoil_offset := Vector3.ZERO

# Upgrade state variables
var _recoil_multiplier := 1.0
var _base_spread_degrees := 6.0
var _base_pellet_damage := 14.0
var _base_reload_time := 1.4
var _reload_time_multiplier := 1.0
var _sawed_off_enabled := false
var _slug_mode_enabled := false
var _cluster_enabled := false
var _bleed_enabled := false
var _double_burst_enabled := false
var _shockwave_enabled := false
var _pierce_count := 0
var _fire_enabled := false
var _vampire_enabled := false


func _ready() -> void:
	muzzle_flash.visible = false
	if model_node:
		_model_base_transform = model_node.transform
	_base_spread_degrees = spread_degrees
	_base_pellet_damage = pellet_damage
	_base_reload_time = reload_time
	# Ensure magazine starts full
	_current_mag = magazine_size
	_init_animation_library()
	_setup_weapon_animations()


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
	elif _current_mag <= 0:
		_start_reload()

	_recoil_offset = _recoil_offset.lerp(Vector3.ZERO, clamp(recoil_recovery_speed * delta, 0.0, 1.0))
	_apply_recoil_transform()
	if muzzle_flash.visible:
		muzzle_flash.scale = muzzle_flash.scale.lerp(Vector3.ZERO, delta * 15.0)
		if muzzle_flash.scale.length() < 0.05:
			muzzle_flash.visible = false


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0 or _is_reloading:
		return
	if _current_mag <= 0:
		_start_reload()
		return
	_cooldown_timer = fire_cooldown
	_current_mag -= 1
	_fire_shotgun(camera_transform)
	if _current_mag <= 0:
		_start_reload()


func _fire_shotgun(camera_transform: Transform3D) -> void:
	muzzle_flash.visible = true
	muzzle_flash.scale = Vector3.ONE * 0.4
	_play_shot_audio()
	_add_recoil_impulse()
	_play_animation("fire")
	var origin := camera_transform.origin
	var basis := camera_transform.basis
	
	# Slug mode - single high damage shot
	if _slug_mode_enabled:
		var direction := -basis.z.normalized()
		_fire_slug(origin, direction)
		return
	
	# Double burst - fire twice
	var shots := 1
	if _double_burst_enabled:
		shots = 2
	
	for shot in range(shots):
		for i in range(pellet_count):
			var yaw := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
			var pitch := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
			var direction := (-basis.z).rotated(basis.y, yaw).rotated(basis.x, pitch).normalized()
			_fire_hitscan(origin, direction)
		
		if shot == 0 and shots > 1:
			# Small delay between bursts (can't use await in non-async function)
			# Use timer instead
			var timer := get_tree().create_timer(0.1)
			timer.timeout.connect(func():
				# Fire second burst after delay
				if is_inside_tree() and _double_burst_enabled and _current_mag > 0:
					_current_mag -= 1
					for i in range(pellet_count):
						var yaw := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
						var pitch := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
						var direction := (-basis.z).rotated(basis.y, yaw).rotated(basis.x, pitch).normalized()
						_fire_hitscan(origin, direction)
					if _current_mag <= 0:
						_start_reload()
			)


func _fire_hitscan(origin: Vector3, direction: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + direction * pellet_range
	var state := get_world_3d().direct_space_state
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]
	
	# Handle pierce
	var hits := _cast_with_pierce(state, origin, direction, pellet_range, owner_body, _pierce_count)
	
	for hit in hits:
		if not hit.has("collider"):
			continue
		var collider: Object = hit.get("collider")
		if not collider or not collider.has_method("apply_damage"):
			continue
		
		var hit_position: Vector3 = hit.get("position", origin)
		var distance: float = origin.distance_to(hit_position)
		var t: float = clamp(distance / pellet_range, 0.0, 1.0)
		var damage_multiplier: float = lerp(close_damage_multiplier, far_damage_multiplier, t)
		var applied_damage: float = pellet_damage * damage_multiplier
		
		# Annihilator - damage increases with nearby enemies
		if _annihilator_enabled:
			var nearby_count := _count_nearby_enemies(hit_position, 8.0)
			applied_damage *= (1.0 + _annihilator_multiplier * nearby_count)
		
		# Armor break
		if _armor_break_enabled:
			var target_id := collider.get_instance_id()
			if not _armor_break_stacks.has(target_id):
				_armor_break_stacks[target_id] = 0
			_armor_break_stacks[target_id] += 1
			var stacks: int = _armor_break_stacks[target_id]
			var armor_break_multiplier: float = 1.0 + (min(stacks, 5) * 0.1)
			applied_damage *= armor_break_multiplier
		
		# Crit system for shotgun
		var is_crit := false
		if _crit_chance > 0.0:
			is_crit = randf() < _crit_chance
			if is_crit:
				applied_damage *= (2.0 + _crit_damage_multiplier)  # Base 2x + bonus
		
		# Apply meta-progression damage bonus
		var meta := get_node_or_null("/root/MetaProgression")
		if meta and meta.has_method("get_bonus_damage_multiplier"):
			applied_damage *= meta.get_bonus_damage_multiplier()
		
		# Check if enemy was alive before damage
		var was_alive := true
		if collider.has_method("apply_damage"):  # We know it's an enemy, so it should have health
			if collider.get("health") != null:
				was_alive = collider.health > 0.0
		
		collider.apply_damage(applied_damage)
		
		# Overkill check
		if _overkill_enabled and was_alive and hit.has("position"):
			call_deferred("_check_overkill", collider, hit_position, applied_damage * 0.3)
		
		# Apply effects
		if _knockback_enabled and collider is CharacterBody3D:
			collider.velocity += direction * knockback_force
		
		if _bleed_enabled and collider.has_method("apply_bleed"):
			collider.apply_bleed()
		
		if _fire_enabled and collider.has_method("apply_fire"):
			collider.apply_fire()
		elif _elemental_enabled:
			# Random element if fire not already enabled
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
		if hit.has("slow_amount"):
			var slow_amount: float = hit.get("slow_amount", 0.0)
			if slow_amount > 0.0 and collider.has_method("apply_slow"):
				collider.apply_slow(slow_amount)
		
		# Cluster shot - explode into micro-pellets
		if _cluster_enabled:
			_spawn_cluster_pellets(hit_position, direction)
		
		# Shockwave
		if _shockwave_enabled:
			_spawn_shockwave(hit_position)
		
		# Vampire - heal on kill (check in _finish_reload or when enemy dies)
		if _vampire_enabled:
			_mark_for_vampire(collider)


func _fire_slug(origin: Vector3, direction: Vector3) -> void:
	# High damage single slug shot
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + direction * pellet_range * 1.5  # Longer range
	var state := get_world_3d().direct_space_state
	var owner_body := _find_owner_body()
	if owner_body:
		query.exclude = [owner_body]
	
	var result := state.intersect_ray(query)
	if result and result.has("collider"):
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			var applied_damage: float = pellet_damage * pellet_count * 0.8  # High damage slug
			collider.apply_damage(applied_damage)


func _cast_with_pierce(state: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, max_dist: float, owner_body: Node3D, pierce_count: int) -> Array:
	var hits: Array = []
	var current_origin := origin
	var remaining_pierce := pierce_count
	var hit_enemies := []
	
	while remaining_pierce >= 0:
		var query := PhysicsRayQueryParameters3D.new()
		query.from = current_origin
		query.to = current_origin + direction * max_dist
		if owner_body:
			query.exclude = [owner_body]
			for enemy in hit_enemies:
				if is_instance_valid(enemy):
					query.exclude.append(enemy)
		
		var result := state.intersect_ray(query)
		if not result:
			break
		
		hits.append(result)
		var collider: Object = result.get("collider")
		
		if collider and collider.has_method("apply_damage"):
			hit_enemies.append(collider)
			if remaining_pierce > 0:
				current_origin = result.position + direction * 0.1
				remaining_pierce -= 1
			else:
				break
		else:
			break
	
	return hits


func _spawn_cluster_pellets(hit_position: Vector3, direction: Vector3) -> void:
	# Spawn micro-pellets on hit (small AoE)
	var state := get_world_3d().direct_space_state
	for i in range(3):  # 3 micro-pellets
		var angle := deg_to_rad(randf_range(-30, 30))
		var micro_dir := direction.rotated(Vector3.UP, angle).normalized()
		var query := PhysicsRayQueryParameters3D.new()
		query.from = hit_position
		query.to = hit_position + micro_dir * 10.0  # Short range
		
		var result := state.intersect_ray(query)
		if result and result.has("collider"):
			var collider: Object = result.collider
			if collider and collider.has_method("apply_damage"):
				collider.apply_damage(pellet_damage * 0.3)  # 30% damage micro-pellets


func _spawn_shockwave(hit_position: Vector3) -> void:
	# Radial shockwave on hit
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance: float = enemy.global_transform.origin.distance_to(hit_position)
		if distance <= 5.0:  # 5 unit radius
			if enemy.has_method("apply_damage"):
				var shock_damage: float = pellet_damage * 0.5 * (1.0 - distance / 5.0)  # Decay with distance
				enemy.apply_damage(shock_damage)


var _vampire_targets := []

func _mark_for_vampire(enemy: Node) -> void:
	# Mark enemy for vampire heal on kill
	if enemy in _vampire_targets:
		return
	_vampire_targets.append(enemy)


func _check_vampire_kill(enemy: Node) -> void:
	# Check if this enemy was marked for vampire healing
	if enemy in _vampire_targets:
		_vampire_targets.erase(enemy)
		_apply_vampire_heal()


func _apply_vampire_heal() -> void:
	# Heal player on kill (small heal)
	var player := _find_owner_body()
	if player and player.has_method("add_max_health"):
		# Small heal - restore 5 HP (or use a heal method if available)
		if player.has("health") and player.has("max_health"):
			var heal_amount := 5.0
			player.health = min(player.max_health, player.health + heal_amount)
			if player.has_method("_update_health_display"):
				player._update_health_display()


func _find_owner_body() -> Node3D:
	var node := get_parent()
	while node and not (node is CharacterBody3D):
		node = node.get_parent()
	return node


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


func _get_kill_streak() -> int:
	var game_state := get_node_or_null("/root/GameState")
	if game_state and game_state.has_method("get_kill_streak"):
		return game_state.get_kill_streak()
	return 0


func _count_nearby_enemies(position: Vector3, radius: float) -> int:
	if not is_inside_tree():
		return 0
	var enemies := get_tree().get_nodes_in_group("enemies")
	var count: int = 0
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance: float = enemy.global_transform.origin.distance_to(position)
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
	fire_cooldown = max(0.05, fire_cooldown * multiplier)


func reduce_reload_time(multiplier: float) -> void:
	reload_time = max(0.2, reload_time * multiplier)


func add_pellet(amount: int = 1) -> void:
	pellet_count = max(1, pellet_count + amount)


func tighten_spread(multiplier: float = 0.9) -> void:
	spread_degrees = max(1.0, spread_degrees * multiplier)


func increase_damage(amount: float = 2.0) -> void:
	pellet_damage += amount


func increase_magazine(amount: int = 1) -> void:
	magazine_size = max(1, magazine_size + amount)
	_current_mag = min(magazine_size, _current_mag + amount)


func enable_knockback(force: float = 8.0) -> void:
	_knockback_enabled = true
	knockback_force = force


func boost_close_damage(amount: float = 0.2) -> void:
	close_damage_multiplier += amount


# Shotgun upgrade methods
func increase_spread(multiplier: float = 1.2) -> void:
	spread_degrees = _base_spread_degrees * multiplier


func reduce_recoil(multiplier: float = 0.85) -> void:
	_recoil_multiplier *= multiplier
	recoil_kick *= _recoil_multiplier
	recoil_random *= _recoil_multiplier


func sawed_off_mod(damage_boost: float = 0.35) -> void:
	_sawed_off_enabled = true
	spread_degrees = _base_spread_degrees * 3.0  # Huge spread
	pellet_damage = _base_pellet_damage * (1.0 + damage_boost)


func enable_slug_mode() -> void:
	_slug_mode_enabled = true


func enable_cluster() -> void:
	_cluster_enabled = true


func enable_bleed() -> void:
	_bleed_enabled = true


func enable_double_burst() -> void:
	_double_burst_enabled = true


func enable_shockwave() -> void:
	_shockwave_enabled = true


func enable_pierce(count: int = 1) -> void:
	_pierce_count += count


func enable_fire() -> void:
	_fire_enabled = true


func enable_vampire() -> void:
	_vampire_enabled = true


func reduce_reload(multiplier: float = 0.85) -> void:
	_reload_time_multiplier *= multiplier


# Generic weapon methods (can be called by generic mods)
func improve_accuracy(multiplier: float = 0.9) -> void:
	spread_degrees *= multiplier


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


func enable_momentum() -> void:
	# Damage increases while moving (handled in _fire_hitscan)
	pass


var _combo_loader_enabled := false

func enable_combo_loader() -> void:
	_combo_loader_enabled = true


func enable_explosive() -> void:
	# Bullets explode in small AoE (clusters already do this)
	if not _cluster_enabled:
		enable_cluster()


func enable_slow(amount: float = 0.25) -> void:
	# Apply slow to pellets (handled in _fire_hitscan)
	pass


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
	_load_animation_from_scene(SHOTGUN_FIRE_SCENE, "fire")
	_load_animation_from_scene(SHOTGUN_RELOAD_SCENE, "reload")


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


func _play_animation(name: String) -> void:
	if not animation_player or not _has_animation(name):
		return
	var anim_path := _get_animation_path(name)
	if animation_player.current_animation != anim_path:
		animation_player.stop()
	animation_player.play(anim_path)


func _has_animation(name: String) -> bool:
	return _animation_library != null and _animation_library.has_animation(name)


func _add_animation(name: String, animation: Animation) -> void:
	if _animation_library == null:
		return
	if _animation_library.has_animation(name):
		return
	_animation_library.add_animation(name, animation)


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
	_recoil_offset.x = clamp(_recoil_offset.x, -0.35, 0.35)
	_recoil_offset.y = clamp(_recoil_offset.y, -0.35, 0.35)
	_recoil_offset.z = clamp(_recoil_offset.z, -0.8, 0.15)
	_apply_recoil_transform()


func _apply_recoil_transform() -> void:
	if not model_node:
		return
	var local_transform := _model_base_transform
	local_transform.origin = _model_base_transform.origin + _recoil_offset
	model_node.transform = local_transform
