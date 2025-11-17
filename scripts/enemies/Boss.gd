extends CharacterBody3D

signal health_changed(current: float, max: float)
signal died

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/BossProjectile.tscn")
const XP_ORB_SCENE: PackedScene = preload("res://scenes/core/XPOrb.tscn")
const SHARD_SCENE: PackedScene = preload("res://scenes/pickups/ShardPickup.tscn")
const HIT_SOUND: AudioStream = preload("res://assets/sound/metalhit.wav")

@export var max_health := 600.0
@export var move_speed := 4.0
@export var acceleration := 4.0
@export var keep_distance := 14.0
@export var attack_cooldown := 2.5
@export var projectile_damage := 25.0
@export var projectile_speed := 24.0
@export var xp_orb_drop := 12
@export var spread_shot_count := 3
@export var spread_angle := 30.0
@export var burst_shot_count := 5
@export var burst_shot_interval := 0.15

@onready var mesh: Node3D = $Model

var health := 0.0
var player: CharacterBody3D
var attack_timer := 0.0
var last_shot_time := 0.0
@export var projectile_interval := 1.5
var attack_pattern_counter := 0
var burst_timer := 0.0
var burst_shots_remaining := 0

# Status effects
var fire_duration := 0.0
var fire_damage_rate := 8.0  # Damage per second
var electric_duration := 0.0
var electric_stun_chance := 0.3
var toxic_stacks := 0
var toxic_damage_per_stack := 3.0
var toxic_duration := 3.0
var slow_multiplier := 1.0
var slow_duration := 0.0
var bleed_stacks := 0
var bleed_damage_per_stack := 4.0
var bleed_duration := 4.0
var armor_shred_stacks := 0
var armor_shred_per_stack := 0.05
var armor_shred_max := 0.5
var base_move_speed := 4.0
var status_light: OmniLight3D = null
var hit_audio: AudioStreamPlayer3D = null


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health = max_health
	base_move_speed = move_speed
	health_changed.emit(health, max_health)
	player = _find_player()
	_create_hit_audio()
	_create_status_indicator()


func _create_status_indicator() -> void:
	status_light = OmniLight3D.new()
	status_light.light_color = Color.WHITE
	status_light.light_energy = 0.0
	status_light.omni_range = 4.0
	status_light.visible = false
	add_child(status_light)
	status_light.position = Vector3(0, 1.0, 0)


func _update_status_light(color: Color, enabled: bool) -> void:
	if status_light:
		status_light.light_color = color
		status_light.visible = enabled
		status_light.light_energy = 5.0 if enabled else 0.0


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
	hit_audio.pitch_scale = 1.0 + randf_range(-0.04, 0.04)
	hit_audio.play()


func _physics_process(delta: float) -> void:
	if not player or not is_instance_valid(player):
		player = _find_player()
		return

	attack_timer -= delta
	burst_timer -= delta
	_process_status_effects(delta)
	_move_logic(delta)
	move_and_slide()

	# Handle burst attacks
	if burst_shots_remaining > 0 and burst_timer <= 0.0:
		_fire_single_projectile()
		burst_shots_remaining -= 1
		if burst_shots_remaining > 0:
			burst_timer = burst_shot_interval
		return

	# Main attack pattern
	if attack_timer <= 0.0 and burst_shots_remaining <= 0:
		attack_timer = attack_cooldown
		_choose_attack_pattern()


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
	
	# Rotate boss to face player
	var desired_angle := atan2(to_player.x, to_player.z)
	rotation.y = lerp_angle(rotation.y, desired_angle, delta * 12.0)
	
	# Ensure mesh follows boss rotation (assuming mesh forward is +Z in local space)
	if mesh:
		mesh.rotation.y = 0.0  # Mesh uses parent's rotation


func _choose_attack_pattern() -> void:
	attack_pattern_counter += 1
	var pattern := attack_pattern_counter % 3
	
	match pattern:
		0:
			# Single projectile (original)
			_fire_single_projectile()
		1:
			# Spread shot (3 projectiles at once)
			_fire_spread_shot()
		2:
			# Burst fire (5 rapid projectiles)
			burst_shots_remaining = burst_shot_count
			burst_timer = burst_shot_interval
			_fire_single_projectile()
			burst_shots_remaining -= 1


func _fire_single_projectile() -> void:
	if not player:
		return
	var projectile = PROJECTILE_SCENE.instantiate()
	projectile.set("speed", projectile_speed)
	projectile.set("damage", projectile_damage)
	var parent := get_tree().current_scene
	if not parent:
		parent = self
	parent.add_child(projectile)
	var start_pos := global_transform.origin + Vector3(0, 2.5, 0)
	if projectile.has_method("launch"):
		# Predict player position for better aiming
		var player_velocity := Vector3.ZERO
		if player is CharacterBody3D:
			player_velocity = (player as CharacterBody3D).velocity
		var prediction_time := (player.global_transform.origin - start_pos).length() / projectile_speed
		var predicted_target := player.global_transform.origin + player_velocity * prediction_time * 0.5
		projectile.launch(start_pos, predicted_target, self)


func _fire_spread_shot() -> void:
	if not player:
		return
	var parent := get_tree().current_scene
	if not parent:
		parent = self
	
	var start_pos := global_transform.origin + Vector3(0, 2.5, 0)
	var player_pos := player.global_transform.origin
	var to_player := player_pos - start_pos
	var base_direction := Vector3(to_player.x, 0, to_player.z).normalized()
	
	# Predict player position for center shot
	var player_velocity := Vector3.ZERO
	if player is CharacterBody3D:
		player_velocity = (player as CharacterBody3D).velocity
	var prediction_time := to_player.length() / projectile_speed
	var predicted_center := player_pos + player_velocity * prediction_time * 0.5
	
	# Get forward and right vectors for spread calculation
	var to_predicted := (predicted_center - start_pos)
	var forward := Vector3(to_predicted.x, 0, to_predicted.z).normalized()
	var right := Vector3(-forward.z, 0, forward.x)
	
	# Calculate spread angles
	var total_angle := deg_to_rad(spread_angle)
	var angle_step := total_angle / (spread_shot_count - 1) if spread_shot_count > 1 else 0.0
	var start_angle := -total_angle / 2.0
	
	for i in range(spread_shot_count):
		var angle_offset := start_angle + (angle_step * i)
		
		# Rotate the forward direction around the Y-axis
		var spread_direction := (forward * cos(angle_offset) + right * sin(angle_offset)).normalized()
		var target_pos := start_pos + spread_direction * 30.0  # Extend direction to create target
		
		var projectile = PROJECTILE_SCENE.instantiate()
		projectile.set("speed", projectile_speed)
		projectile.set("damage", projectile_damage)
		parent.add_child(projectile)
		if projectile.has_method("launch"):
			projectile.launch(start_pos, target_pos, self)


func apply_damage(amount: float) -> void:
	# Apply armor shred
	var actual_damage := amount
	if armor_shred_stacks > 0:
		var shred_multiplier := armor_shred_stacks * armor_shred_per_stack
		shred_multiplier = min(shred_multiplier, armor_shred_max)
		actual_damage *= (1.0 + shred_multiplier)
	
	health -= actual_damage
	health_changed.emit(max(health, 0.0), max_health)
	_play_hit_sound()
	if health <= 0.0:
		_die()
	health = max(0.0, health)  # Ensure health doesn't go negative


func _process_status_effects(delta: float) -> void:
	# Fire effect
	if fire_duration > 0.0:
		fire_duration -= delta
		var fire_damage := fire_damage_rate * delta
		health -= fire_damage
		health = max(0.0, health)
		health_changed.emit(max(health, 0.0), max_health)
		if health <= 0.0:
			_die()
			return
		_update_status_light(Color(1.0, 0.3, 0.0), fire_duration > 0.0)
		if fire_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Electric effect
	if electric_duration > 0.0:
		electric_duration -= delta
		if randf() < electric_stun_chance * delta:
			slow_multiplier = min(slow_multiplier, 0.5)
			slow_duration = max(slow_duration, 0.3)
		_update_status_light(Color(0.3, 0.6, 1.0), electric_duration > 0.0)
		if electric_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Toxic effect
	if toxic_stacks > 0:
		toxic_duration -= delta
		var toxic_damage := toxic_damage_per_stack * toxic_stacks * delta
		health -= toxic_damage
		health = max(0.0, health)
		health_changed.emit(max(health, 0.0), max_health)
		if health <= 0.0:
			_die()
			return
		if toxic_duration <= 0.0:
			toxic_stacks = 0
		_update_status_light(Color(0.5, 1.0, 0.3), toxic_stacks > 0)
		if toxic_stacks <= 0:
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
		health = max(0.0, health)
		health_changed.emit(max(health, 0.0), max_health)
		if health <= 0.0:
			_die()
			return
		if bleed_duration <= 0.0:
			bleed_stacks = 0


# Status effect application methods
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
	if not is_inside_tree():
		return
	if not SHARD_SCENE:
		return
	for i in range(6):
		var shard: Area3D = SHARD_SCENE.instantiate()
		parent.add_child(shard)
		var shard_transform := shard.global_transform
		shard_transform.origin = global_transform.origin + Vector3(randf_range(-1.5, 1.5), randf_range(-0.5, 0.5), randf_range(-1.5, 1.5))
		shard.global_transform = shard_transform
		if "shard_amount" in shard:
			shard.shard_amount = 2


func _find_player() -> CharacterBody3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0]
