extends CharacterBody3D

const XP_ORB_SCENE: PackedScene = preload("res://scenes/core/XPOrb.tscn")
const SHARD_SCENE: PackedScene = preload("res://scenes/pickups/ShardPickup.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/RobotProjectile.tscn")
const HIT_SOUND: AudioStream = preload("res://assets/sound/metalhit.wav")

@export var move_speed := 4.0
@export var acceleration := 6.0
@export var max_health := 20.0  # Reduced from 30.0
@export var shoot_range := 15.0  # Range at which robot will shoot
@export var shoot_cooldown := 2.0
@export var projectile_damage := 10.0  # Reduced from 15.0
@export var projectile_speed := 12.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var cannon: Node3D = $Cannon
@onready var muzzle_flash: GPUParticles3D = $Cannon/MuzzleFlash
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController

var health := 0.0
var target: Node3D = null
var shoot_timer := 0.0
var dying := false
var death_completed := false

# Status effects (same as drone)
var fire_duration := 0.0
var fire_damage_rate := 5.0
var electric_duration := 0.0
var electric_stun_chance := 0.3
var toxic_stacks := 0
var toxic_damage_per_stack := 2.0
var toxic_duration := 3.0
var slow_multiplier := 1.0
var slow_duration := 0.0
var bleed_stacks := 0
var bleed_damage_per_stack := 3.0
var bleed_duration := 4.0
var armor_shred_stacks := 0
var armor_shred_per_stack := 0.05
var armor_shred_max := 0.5
var base_move_speed := 4.0
var status_light: OmniLight3D = null
var hit_audio: AudioStreamPlayer3D = null


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	base_move_speed = move_speed
	nav_agent.path_desired_distance = 0.5
	nav_agent.target_desired_distance = 1.0
	# Wait for navigation to be ready
	call_deferred("_on_navigation_ready")
	_create_status_indicator()
	if muzzle_flash:
		muzzle_flash.emitting = false
	_create_hit_audio()


func _on_navigation_ready() -> void:
	# Navigation agent needs one frame to be ready
	if nav_agent:
		nav_agent.avoidance_enabled = false  # Disable avoidance for simpler movement


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	
	if dying:
		_update_death(delta)
		return
	
	if not target or not is_instance_valid(target):
		target = _find_player()
		if not target:
			return
	
	if not is_instance_valid(target):
		return
	
	shoot_timer -= delta
	
	# Process status effects
	_process_status_effects(delta)
	
	# Check if in range to shoot
	var distance_to_target := global_transform.origin.distance_to(target.global_transform.origin)
	
	if distance_to_target <= shoot_range and shoot_timer <= 0.0:
		# Stop moving and shoot
		velocity = velocity.lerp(Vector3.ZERO, acceleration * delta * 2.0)
		_shoot_at_target()
	else:
		# Move towards player
		_move_towards_target(delta)
	
	move_and_slide()
	_face_target(delta)


func _move_towards_target(delta: float) -> void:
	if not target:
		return
	
	# Update navigation target
	if nav_agent:
		nav_agent.target_position = target.global_transform.origin
	
	# Simple direct movement towards target (navigation can be unreliable)
	var direction_to_target := (target.global_transform.origin - global_transform.origin)
	direction_to_target.y = 0  # Keep on ground
	if direction_to_target.length() > 0.1:
		direction_to_target = direction_to_target.normalized()
		velocity = velocity.lerp(direction_to_target * move_speed * slow_multiplier, acceleration * delta)
	else:
		velocity = velocity.lerp(Vector3.ZERO, acceleration * delta)
	velocity.y = 0  # Ensure robot stays on ground


func _face_target(delta: float) -> void:
	if not target:
		return
	var direction_to_target := (target.global_transform.origin - global_transform.origin).normalized()
	direction_to_target.y = 0  # Keep robot upright
	if direction_to_target.length() > 0.1:
		var target_rotation := atan2(direction_to_target.x, direction_to_target.z)
		rotation.y = lerp_angle(rotation.y, target_rotation, 5.0 * delta)


func _shoot_at_target() -> void:
	if not target or not is_instance_valid(target):
		return
	
	shoot_timer = shoot_cooldown
	
	# Calculate target position (predict player movement)
	var target_pos := target.global_transform.origin
	if target is CharacterBody3D:
		var target_velocity := (target as CharacterBody3D).velocity
		# Predict where player will be
		var time_to_hit := global_transform.origin.distance_to(target_pos) / projectile_speed
		target_pos += target_velocity * time_to_hit
		target_pos.y += 0.5  # Aim slightly above ground
	
	# Get cannon position (head of robot)
	var cannon_pos: Vector3
	if cannon:
		cannon_pos = cannon.global_transform.origin
	else:
		cannon_pos = global_transform.origin + Vector3(0, 1.2, 0)  # Fallback if cannon not found
	
	# Spawn projectile
	var projectile: Area3D = PROJECTILE_SCENE.instantiate()
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(projectile)
		if projectile.has_method("launch"):
			projectile.launch(cannon_pos, target_pos, self)
	
	# Muzzle flash
	if muzzle_flash:
		muzzle_flash.emitting = true
		get_tree().create_timer(0.1).timeout.connect(func():
			if muzzle_flash:
				muzzle_flash.emitting = false)


func _find_player() -> CharacterBody3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as CharacterBody3D


func apply_damage(amount: float) -> void:
	if dying:
		return
	# Apply armor shred
	var actual_damage := amount
	if armor_shred_stacks > 0:
		var shred_multiplier := armor_shred_stacks * armor_shred_per_stack
		shred_multiplier = min(shred_multiplier, armor_shred_max)
		actual_damage *= (1.0 + shred_multiplier)
	
	health -= actual_damage
	_spawn_damage_text(actual_damage)
	_spawn_hit_sparks()
	_play_hit_sound()
	if health <= 0.0:
		_die()


func _die() -> void:
	if dying:
		return
	dying = true
	_spawn_explosion()
	if game_state:
		game_state.register_kill(5)
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system and score_system.has_method("add_kill_reward"):
		score_system.add_kill_reward()
	_spawn_xp_orb()
	_maybe_drop_shard()
	queue_free()


func _update_death(delta: float) -> void:
	# Simple death animation - fall over
	rotation.y += delta * 2.0
	rotation.x += delta * 0.5
	velocity = Vector3.ZERO
	move_and_slide()
	if rotation.x > PI / 2.0:
		queue_free()


func _spawn_damage_text(amount: float) -> void:
	var layers := get_tree().get_nodes_in_group("damage_text_layer")
	if layers.is_empty():
		return
	var layer := layers[0]
	if layer and layer.has_method("show_damage"):
		layer.show_damage(amount, global_transform.origin + Vector3(0, 1.2, 0))


func _spawn_hit_sparks() -> void:
	var parent := get_tree().current_scene if get_tree() and get_tree().current_scene else get_tree().root
	if not parent:
		return
	var camera := get_viewport().get_camera_3d()
	var hit_direction := Vector3.ZERO
	if camera:
		hit_direction = (camera.global_transform.origin - global_transform.origin).normalized()
	else:
		hit_direction = Vector3.FORWARD
	var spawn_origin := global_transform.origin + hit_direction * 0.6 + Vector3(0, 0.4, 0)
	var sparks := GPUParticles3D.new()
	sparks.amount = 45
	sparks.one_shot = true
	sparks.lifetime = 0.35
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.1)
	sparks.draw_passes = 1
	sparks.draw_pass_1 = quad
	var mat := ParticleProcessMaterial.new()
	mat.gravity = Vector3(0, -6.0, 0)
	mat.initial_velocity_min = 14.0
	mat.initial_velocity_max = 28.0
	mat.direction = hit_direction
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.15, 0.15, 0.15)
	mat.scale_min = 0.2
	mat.scale_max = 0.5
	mat.color = Color(1.0, 0.9, 0.6, 1.0)
	var spark_material := StandardMaterial3D.new()
	spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.albedo_color = Color(1.0, 0.9, 0.6, 1.0)
	spark_material.emission_enabled = true
	spark_material.emission = Color(1.5, 1.2, 0.8, 1.0)
	spark_material.emission_energy_multiplier = 2.0
	sparks.process_material = mat
	sparks.material_override = spark_material
	parent.add_child(sparks)
	sparks.global_transform.origin = spawn_origin
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)


func _spawn_explosion() -> void:
	if not is_inside_tree():
		return
	var particles := GPUParticles3D.new()
	particles.amount = 40
	particles.one_shot = true
	particles.lifetime = 0.5
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3(0, -9.0, 0)
	material.initial_velocity_min = 5.0
	material.initial_velocity_max = 12.0
	material.color = Color(1.0, 0.4, 0.2, 1.0)
	particles.process_material = material
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(particles)
		particles.global_transform.origin = global_transform.origin
		particles.emitting = true
		particles.finished.connect(particles.queue_free)


func _spawn_xp_orb() -> void:
	if not is_inside_tree():
		return
	var orb: Node3D = XP_ORB_SCENE.instantiate()
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(orb)
		var spawn_transform := orb.transform
		spawn_transform.origin = global_transform.origin + Vector3(randf_range(-0.5, 0.5), 0.5, randf_range(-0.5, 0.5))
		orb.transform = spawn_transform


func _maybe_drop_shard() -> void:
	if not is_inside_tree():
		return
	if not SHARD_SCENE:
		print("[Robot] SHARD_SCENE is null!")
		return
	var drop_chance := 0.35  # 35% base chance
	var level_system := get_node_or_null("/root/LevelSystem")
	if level_system:
		drop_chance += float(level_system.luck) * 0.005
	var meta := get_node_or_null("/root/MetaProgression")
	if meta and meta.has_method("get_bonus_shard_multiplier"):
		drop_chance *= meta.get_bonus_shard_multiplier()
	drop_chance = clamp(drop_chance, 0.0, 0.95)
	if randf() > drop_chance:
		return
	var shard: Area3D = SHARD_SCENE.instantiate()
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(shard)
		var spawn_transform := shard.transform
		spawn_transform.origin = global_transform.origin + Vector3(randf_range(-0.5, 0.5), 0.5, randf_range(-0.5, 0.5))
		shard.transform = spawn_transform
		print("[Robot] Dropped shard at ", shard.global_transform.origin)


func _process_status_effects(delta: float) -> void:
	if dying:
		return
	
	# Fire effect
	if fire_duration > 0.0:
		fire_duration -= delta
		var fire_damage := fire_damage_rate * delta
		health -= fire_damage
		if health <= 0.0:
			_die()
		_update_status_light(Color(1.0, 0.3, 0.0), fire_duration > 0.0)
		if fire_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Electric effect
	if electric_duration > 0.0:
		electric_duration -= delta
		if randf() < electric_stun_chance * delta:
			slow_multiplier = min(slow_multiplier, 0.5)
			slow_duration = max(slow_duration, 0.2)
		_update_status_light(Color(0.3, 0.6, 1.0), electric_duration > 0.0)
		if electric_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Toxic effect
	if toxic_stacks > 0:
		toxic_duration -= delta
		var toxic_damage := toxic_damage_per_stack * toxic_stacks * delta
		health -= toxic_damage
		if health <= 0.0:
			_die()
		if toxic_duration <= 0.0:
			toxic_stacks = 0
		_update_status_light(Color(0.5, 1.0, 0.3), toxic_stacks > 0)
		if toxic_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Slow effect
	if slow_duration > 0.0:
		slow_duration -= delta
		move_speed = base_move_speed * slow_multiplier
		if slow_duration <= 0.0:
			slow_multiplier = 1.0
			move_speed = base_move_speed
	
	# Bleed effect
	if bleed_stacks > 0:
		bleed_duration -= delta
		var bleed_damage := bleed_damage_per_stack * bleed_stacks * delta
		health -= bleed_damage
		if health <= 0.0:
			_die()
		if bleed_duration <= 0.0:
			bleed_stacks = 0
		if bleed_duration <= 0.0:
			_update_status_light(Color.WHITE, false)


func apply_fire() -> void:
	fire_duration = 3.0
	_update_status_light(Color(1.0, 0.3, 0.0), true)


func apply_electric() -> void:
	electric_duration = 2.0
	_update_status_light(Color(0.3, 0.6, 1.0), true)


func apply_poison() -> void:
	toxic_stacks += 1
	toxic_stacks = min(toxic_stacks, 10)
	toxic_duration = 3.0
	_update_status_light(Color(0.5, 1.0, 0.3), true)


func apply_slow(amount: float) -> void:
	slow_multiplier = min(slow_multiplier, 1.0 - amount)
	slow_duration = max(slow_duration, 2.0)


func apply_bleed() -> void:
	bleed_stacks += 1
	bleed_stacks = min(bleed_stacks, 5)
	bleed_duration = 4.0


func apply_armor_shred(amount: float) -> void:
	armor_shred_stacks += 1
	armor_shred_stacks = min(armor_shred_stacks, 10)


func _create_status_indicator() -> void:
	if status_light:
		return
	status_light = OmniLight3D.new()
	status_light.light_energy = 1500.0
	status_light.omni_range = 3.0
	add_child(status_light)
	status_light.global_transform.origin = global_transform.origin + Vector3(0, 1.0, 0)


func _create_hit_audio() -> void:
	if hit_audio and is_instance_valid(hit_audio):
		return
	hit_audio = AudioStreamPlayer3D.new()
	hit_audio.name = "HitAudio"
	hit_audio.stream = HIT_SOUND
	hit_audio.autoplay = false
	hit_audio.unit_size = 1.0
	# Make the hit sound clearly audible and not overly attenuated
	hit_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	hit_audio.volume_db = 4.0
	hit_audio.bus = "SFX"
	add_child(hit_audio)


func _play_hit_sound() -> void:
	if not hit_audio or not is_instance_valid(hit_audio):
		return
	hit_audio.pitch_scale = 1.0 + randf_range(-0.05, 0.05)
	hit_audio.play()


func _update_status_light(color: Color, active: bool) -> void:
	if not status_light:
		return
	if active:
		status_light.light_color = color
		status_light.visible = true
	else:
		status_light.visible = false
