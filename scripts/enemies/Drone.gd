extends CharacterBody3D

const XP_ORB_SCENE: PackedScene = preload("res://scenes/core/XPOrb.tscn")
const SHARD_SCENE: PackedScene = preload("res://scenes/pickups/ShardPickup.tscn")
const HIT_SOUND: AudioStream = preload("res://assets/sound/metalhit.wav")

@export var move_speed := 6.0
@export var acceleration := 8.0
@export var melee_range := 1.5
@export var melee_damage := 12.0  # Reduced from 20.0
@export var attack_cooldown := 1.0
@export var min_attack_distance := 1.0  # Minimum distance from player when attacking
@export var max_health := 15.0  # Reduced from 20.0
@export var vertical_speed := 5.0
@export var vertical_acceleration := 6.0
@export var hover_offset := 1.2
@export var hover_bob_amplitude := 0.3
@export var hover_bob_frequency := 2.0
@export var separation_distance := 3.5
@export var separation_strength := 12.0
@export var preferred_approach_distance := 4.0
@export var charge_speed_multiplier := 2.5
@export var charge_windup_time := 0.8
@export var charge_duration := 1.2
@export var charge_cooldown := 4.0
@export var charge_damage_multiplier := 1.5

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var mesh: Node3D = _find_mesh_node()
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController

var health := 0.0
var target: Node3D = null
var attack_timer := 0.0
var bob_time: float = 0.0
const DAMAGE_LABEL_SCENE := preload("res://scenes/ui/DamageText3D.tscn")
var dying := false
var death_completed := false
var crash_rot_speed := Vector3.ZERO
var crash_timer := 0.0

# AI State Machine
enum DroneState {
	APPROACHING,
	CHARGING_WINDUP,
	CHARGING,
	COOLDOWN
}
var current_state := DroneState.APPROACHING
var state_timer := 0.0
var preferred_angle := 0.0  # Angle around player this drone prefers
var charge_direction := Vector3.ZERO
var charge_target_position := Vector3.ZERO
var charge_indicator_light: OmniLight3D = null
var charge_has_hit := false  # Prevent multiple hits during a single charge
var charge_check_timer := 0.0  # Separate timer for charge probability check

# Status effects
var fire_duration := 0.0
var fire_damage_rate := 5.0  # Damage per second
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
var armor_shred_per_stack := 0.05  # 5% per stack
var armor_shred_max := 0.5  # Max 50% armor shred
var base_move_speed := 6.0
var status_light: OmniLight3D = null
var hit_audio: AudioStreamPlayer3D = null


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	base_move_speed = move_speed
	nav_agent.path_desired_distance = 0.5
	nav_agent.target_desired_distance = 0.1
	# Each drone gets a random preferred angle to spread out
	preferred_angle = randf() * TAU
	# Randomize charge check timer so not all drones check at once
	charge_check_timer = randf_range(2.0, 4.0)
	_create_charge_indicator()
	_create_status_indicator()
	_create_hit_audio()


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	
	bob_time += delta
	state_timer -= delta
	charge_check_timer -= delta
	
	if dying:
		_update_crash_motion(delta)
		if is_inside_tree():
			move_and_slide()
		crash_timer -= delta
		if is_on_floor() and not death_completed:
			_finish_death()
		elif crash_timer <= 0.0 and not death_completed:
			_finish_death()
		return
	
	if not target or not is_instance_valid(target):
		target = _find_player()
		if not target:
			return

	if not is_instance_valid(target):
		return

	_update_ai_state(delta)
	
	if is_inside_tree():
		move_and_slide()
		_rotate_mesh_toward_velocity(delta)

	if attack_timer > 0.0:
		attack_timer -= delta

	if current_state == DroneState.APPROACHING and attack_timer <= 0.0:
		var distance := _distance_to_target()
		if distance <= melee_range:
			attack_timer = attack_cooldown
			_perform_attack()
	
	# Process status effects
	_process_status_effects(delta)


func _distance_to_target() -> float:
	if not target or not is_instance_valid(target) or not is_inside_tree():
		return INF
	if not (target as Node3D).is_inside_tree():
		return INF
	return global_transform.origin.distance_to(target.global_transform.origin)


func _update_ai_state(delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(target):
		return
	
	var target_position := target.global_transform.origin
	var to_target := target_position - global_transform.origin
	var distance := to_target.length()
	
	match current_state:
		DroneState.APPROACHING:
			_approach_player(delta, target_position, distance)
			# Check if we should start a charge (only check when timer expires, 25% chance)
			if charge_check_timer <= 0.0 and distance > preferred_approach_distance * 0.8 and distance < preferred_approach_distance * 2.5:
				if randf() < 0.25:  # 25% chance to start charge
					_start_charge()
				else:
					# Reset check timer even if we don't charge
					charge_check_timer = randf_range(3.0, 6.0)
		
		DroneState.CHARGING_WINDUP:
			if state_timer <= 0.0:
				_execute_charge()
			else:
				# During windup, completely stop horizontal movement and glow
				_apply_windup_visuals()
				# Immediately stop horizontal velocity (no lerp to prevent jittering)
				velocity.x = 0.0
				velocity.z = 0.0
				# Still allow vertical movement for hovering
				if target and is_instance_valid(target):
					var target_pos := target.global_transform.origin
					var desired_height := target_pos.y + hover_offset
					var height_diff := desired_height - global_transform.origin.y
					velocity.y = lerp(velocity.y, clamp(height_diff, -vertical_speed, vertical_speed), delta * vertical_acceleration)
		
		DroneState.CHARGING:
			_execute_charge_movement(delta)
			if state_timer <= 0.0:
				_end_charge()
		
		DroneState.COOLDOWN:
			if state_timer <= 0.0:
				current_state = DroneState.APPROACHING
				charge_check_timer = randf_range(3.0, 6.0)  # Reset charge check timer
			else:
				# During cooldown, still approach but slower
				_approach_player(delta, target_position, distance, 0.5)


func _approach_player(delta: float, target_position: Vector3, distance: float, speed_mult: float = 1.0) -> void:
	if not is_inside_tree():
		return
	
	var to_target := target_position - global_transform.origin
	var horizontal := Vector3(to_target.x, 0.0, to_target.z)
	var horizontal_distance := horizontal.length()
	
	# Check if player is moving (for dead zone logic)
	var player_moving := true
	if target and target is CharacterBody3D:
		var player_velocity := (target as CharacterBody3D).velocity
		var player_speed := Vector3(player_velocity.x, 0.0, player_velocity.z).length()
		player_moving = player_speed > 0.5  # Player is moving if speed > 0.5
	
	# If very close to attack range, move directly toward player but maintain minimum distance
	var is_in_attack_range := distance <= melee_range * 2.5
	var is_too_close := distance < min_attack_distance
	var is_in_good_range := distance >= min_attack_distance and distance <= melee_range * 1.5
	
	# Dead zone: if in good attack position and player isn't moving, just stop
	if is_in_good_range and not player_moving and horizontal_distance < 0.3:
		# In good position and player stopped - stop moving to prevent jitter
		velocity.x = lerp(velocity.x, 0.0, acceleration * delta * 5.0)
		velocity.z = lerp(velocity.z, 0.0, acceleration * delta * 5.0)
		# Still allow vertical movement for hovering
		var bob := sin(bob_time * hover_bob_frequency) * hover_bob_amplitude
		var desired_height := target_position.y + hover_offset + bob
		var height_diff := desired_height - global_transform.origin.y
		var clamped_vertical: float = clamp(height_diff, -vertical_speed, vertical_speed)
		velocity.y = lerp(velocity.y, clamped_vertical, vertical_acceleration * delta)
		return
	
	var approach_direction := Vector3.ZERO
	if is_in_attack_range:
		if is_too_close:
			# Too close - back away from player (only if player is moving or we're really too close)
			if horizontal_distance > 0.15:  # Only back away if there's meaningful horizontal distance
				approach_direction = -horizontal.normalized()
		elif is_in_good_range:
			# In good attack range - minimal or no movement
			if horizontal_distance > 0.25:
				# Only move if there's meaningful distance to close
				approach_direction = horizontal.normalized() * 0.5
			# Otherwise, approach_direction stays zero (no movement)
		else:
			# Close enough to attack but need to get closer
			if horizontal_distance > 0.1:
				approach_direction = horizontal.normalized()
	else:
		# Calculate preferred position angle (spread around player)
		var angle_offset := preferred_angle + (get_instance_id() % 8) * (TAU / 8.0)  # 8 different angles
		var preferred_direction := Vector3(cos(angle_offset), 0, sin(angle_offset))
		var preferred_position := target_position + preferred_direction * preferred_approach_distance
		
		# Move toward preferred position instead of directly at player
		var to_preferred := (preferred_position - global_transform.origin)
		to_preferred.y = 0.0
		if to_preferred.length() > 0.1:
			approach_direction = to_preferred.normalized()
		elif horizontal_distance > 0.1:
			approach_direction = horizontal.normalized()
	
	# Apply separation from other enemies (reduced when very close)
	var separation_force := _calculate_separation()
	var separation_multiplier := 1.0
	if is_in_attack_range:
		# Reduce separation when close to attack - allow them to get in range
		separation_multiplier = 0.3
		# Disable separation completely when in good range and player stopped to prevent jitter
		if is_in_good_range and not player_moving:
			separation_multiplier = 0.0
	
	# Only apply separation if it won't cause jittering
	if separation_multiplier > 0.0:
		approach_direction += separation_force * separation_strength * separation_multiplier
	
	# Normalize and apply
	if approach_direction.length() > 0.15:  # Increased threshold to prevent micro-movements
		approach_direction = approach_direction.normalized()
		var desired_velocity := approach_direction * move_speed * speed_mult
		# If too close to player, reduce speed to prevent overlap
		if is_too_close:
			desired_velocity *= 0.5
		velocity.x = lerp(velocity.x, desired_velocity.x, acceleration * delta)
		velocity.z = lerp(velocity.z, desired_velocity.z, acceleration * delta)
	else:
		# Stop horizontal movement if no clear direction
		velocity.x = lerp(velocity.x, 0.0, acceleration * delta * 4.0)
		velocity.z = lerp(velocity.z, 0.0, acceleration * delta * 4.0)
	
	# Vertical movement (hover)
	var bob := sin(bob_time * hover_bob_frequency) * hover_bob_amplitude
	var desired_height := target_position.y + hover_offset + bob
	var height_diff := desired_height - global_transform.origin.y
	var clamped_vertical: float = clamp(height_diff, -vertical_speed, vertical_speed)
	velocity.y = lerp(velocity.y, clamped_vertical, vertical_acceleration * delta)


func _calculate_separation() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	
	var separation := Vector3.ZERO
	var enemies := get_tree().get_nodes_in_group("enemies")
	var count := 0
	
	for enemy in enemies:
		if enemy == self or not is_instance_valid(enemy) or not (enemy as Node3D).is_inside_tree():
			continue
		var enemy_pos := (enemy as Node3D).global_transform.origin
		var to_enemy := global_transform.origin - enemy_pos
		to_enemy.y = 0.0  # Only separate horizontally
		var distance := to_enemy.length()
		
		if distance > 0.1 and distance < separation_distance:
			var strength := 1.0 - (distance / separation_distance)
			separation += to_enemy.normalized() * strength
			count += 1
	
	if count > 0:
		separation /= float(count)
	
	return separation.normalized()


func _start_charge() -> void:
	if not target or not is_inside_tree():
		return
	current_state = DroneState.CHARGING_WINDUP
	state_timer = charge_windup_time
	charge_has_hit = false  # Reset hit flag
	charge_target_position = target.global_transform.origin
	charge_direction = (charge_target_position - global_transform.origin).normalized()
	_update_charge_indicator(true)


func _execute_charge() -> void:
	if not is_inside_tree() or not target:
		return
	current_state = DroneState.CHARGING
	state_timer = charge_duration
	charge_has_hit = false  # Reset hit flag for the charge
	# Predict player position with some error (makes it dodgeable)
	if target and target is CharacterBody3D:
		var player_velocity := (target as CharacterBody3D).velocity
		var travel_time := charge_duration * 0.7
		# Add prediction error (random offset) to make charges miss sometimes
		var prediction_error := Vector3(
			randf_range(-1.5, 1.5),  # Random horizontal error
			0.0,
			randf_range(-1.5, 1.5)
		)
		charge_target_position = target.global_transform.origin + player_velocity * travel_time + prediction_error
	else:
		charge_target_position = target.global_transform.origin
	charge_direction = (charge_target_position - global_transform.origin).normalized()


func _execute_charge_movement(delta: float) -> void:
	if not is_inside_tree():
		return
	
	# During charge, use fixed predicted direction (only slight corrections for height)
	# This makes charges more dodgeable since they don't continuously track
	if target and is_instance_valid(target):
		var target_pos := target.global_transform.origin
		var to_target := target_pos - global_transform.origin
		var distance_to_target := to_target.length()
		
		# Much smaller hitbox during charge - only hit if VERY close
		# Reduced from melee_range * 1.5 (2.25) to melee_range * 0.5 (0.75)
		if not charge_has_hit and distance_to_target <= melee_range * 0.5:
			if target.has_method("apply_damage"):
				target.apply_damage(melee_damage * charge_damage_multiplier, self)
				charge_has_hit = true
				_end_charge()
				return
		
		# Charge toward fixed predicted position (don't continuously track)
		# Only make small adjustments if we're way off course
		var to_predicted := charge_target_position - global_transform.origin
		var horizontal := Vector3(to_predicted.x, 0.0, to_predicted.z)
		var horizontal_distance := horizontal.length()
		
		# Use fixed direction with only slight corrections (makes it dodgeable)
		if horizontal_distance > 0.2:
			# Slight correction toward predicted target, but mostly use fixed direction
			var corrected_dir := horizontal.normalized()
			# Blend fixed direction with slight correction (80% fixed, 20% correction)
			charge_direction = charge_direction.lerp(corrected_dir, delta * 2.0).normalized()
			var charge_velocity := charge_direction * move_speed * charge_speed_multiplier
			velocity.x = charge_velocity.x
			velocity.z = charge_velocity.z
		else:
			# Very close to predicted position, just use fixed direction
			var charge_velocity := charge_direction * move_speed * charge_speed_multiplier
			velocity.x = charge_velocity.x
			velocity.z = charge_velocity.z
		
		# Maintain height during charge (only vertical tracking)
		var desired_height := target_pos.y + hover_offset
		var height_diff := desired_height - global_transform.origin.y
		velocity.y = lerp(velocity.y, clamp(height_diff, -vertical_speed, vertical_speed), delta * vertical_acceleration)
	else:
		# No target - end charge early
		_end_charge()


func _end_charge() -> void:
	current_state = DroneState.COOLDOWN
	state_timer = charge_cooldown
	_update_charge_indicator(false)
	velocity = velocity * 0.3  # Slow down after charge


func _apply_windup_visuals() -> void:
	if charge_indicator_light:
		var intensity := 1.0 + sin(bob_time * 20.0) * 0.5
		charge_indicator_light.light_energy = intensity * 4.0


func _create_charge_indicator() -> void:
	charge_indicator_light = OmniLight3D.new()
	charge_indicator_light.light_color = Color(1.0, 0.3, 0.2)
	charge_indicator_light.light_energy = 0.0
	charge_indicator_light.omni_range = 2.5
	charge_indicator_light.visible = false
	add_child(charge_indicator_light)
	charge_indicator_light.position = Vector3(0, 0.5, 0)


func _create_status_indicator() -> void:
	status_light = OmniLight3D.new()
	status_light.light_color = Color.WHITE
	status_light.light_energy = 0.0
	status_light.omni_range = 2.0
	status_light.visible = false
	add_child(status_light)
	status_light.position = Vector3(0, 0.3, 0)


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


func _update_status_light(color: Color, enabled: bool) -> void:
	if status_light:
		status_light.light_color = color
		status_light.visible = enabled
		status_light.light_energy = 3.0 if enabled else 0.0


func _update_charge_indicator(enabled: bool) -> void:
	if charge_indicator_light:
		charge_indicator_light.visible = enabled


func _perform_attack() -> void:
	if target and target.has_method("apply_damage"):
		target.apply_damage(melee_damage, self)


func apply_damage(amount: float) -> void:
	if dying:
		return
	# Apply armor shred
	var actual_damage := amount
	if armor_shred_stacks > 0:
		var shred_multiplier := armor_shred_stacks * armor_shred_per_stack
		shred_multiplier = min(shred_multiplier, armor_shred_max)
		actual_damage *= (1.0 + shred_multiplier)  # More damage with shredded armor
	
	health -= actual_damage
	_spawn_damage_text(actual_damage)
	_spawn_hit_sparks()
	_play_hit_sound()
	if health <= 0.0:
		_start_crash()


func _process_status_effects(delta: float) -> void:
	if dying:
		return
	
	# Fire effect
	if fire_duration > 0.0:
		fire_duration -= delta
		var fire_damage := fire_damage_rate * delta
		health -= fire_damage
		if health <= 0.0:
			_start_crash()
		# Update visual
		_update_status_light(Color(1.0, 0.3, 0.0), fire_duration > 0.0)
		if fire_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Electric effect
	if electric_duration > 0.0:
		electric_duration -= delta
		# Chance to stun (slow movement temporarily)
		if randf() < electric_stun_chance * delta:
			slow_multiplier = min(slow_multiplier, 0.5)  # 50% speed
			slow_duration = max(slow_duration, 0.2)  # Stun for 0.2 seconds
		_update_status_light(Color(0.3, 0.6, 1.0), electric_duration > 0.0)
		if electric_duration <= 0.0:
			_update_status_light(Color.WHITE, false)
	
	# Toxic effect
	if toxic_stacks > 0:
		toxic_duration -= delta
		var toxic_damage := toxic_damage_per_stack * toxic_stacks * delta
		health -= toxic_damage
		if health <= 0.0:
			_start_crash()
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
		if health <= 0.0:
			_start_crash()
		if bleed_duration <= 0.0:
			bleed_stacks = 0
		if bleed_stacks <= 0:
			_update_status_light(Color.WHITE, false)


# Status effect application methods
func apply_fire() -> void:
	fire_duration = 3.0  # 3 seconds
	_update_status_light(Color(1.0, 0.3, 0.0), true)


func apply_electric() -> void:
	electric_duration = 2.0  # 2 seconds
	_update_status_light(Color(0.3, 0.6, 1.0), true)


func apply_poison() -> void:
	toxic_stacks += 1
	toxic_stacks = min(toxic_stacks, 10)  # Max 10 stacks
	toxic_duration = 3.0
	_update_status_light(Color(0.5, 1.0, 0.3), true)


func apply_slow(amount: float) -> void:
	slow_multiplier = min(slow_multiplier, 1.0 - amount)  # Stack slows
	slow_duration = max(slow_duration, 2.0)  # 2 second duration


func apply_bleed() -> void:
	bleed_stacks += 1
	bleed_stacks = min(bleed_stacks, 5)  # Max 5 stacks
	bleed_duration = 4.0


func apply_armor_shred(amount: float) -> void:
	armor_shred_stacks += 1
	armor_shred_stacks = min(armor_shred_stacks, 10)  # Max 10 stacks = 50% shred


func _start_crash() -> void:
	if dying:
		return
	dying = true
	crash_timer = 3.0
	attack_timer = 9999.0
	if nav_agent:
		nav_agent.set_physics_process(false)
	crash_rot_speed = Vector3(
		randf_range(-3.0, 3.0),
		randf_range(-2.0, 2.0),
		randf_range(-3.0, 3.0)
	)
	if is_on_floor():
		_finish_death()


func _update_crash_motion(delta: float) -> void:
	velocity.y = lerp(velocity.y, -12.0, delta * 2.0)
	velocity.x = lerp(velocity.x, 0.0, delta * 1.5)
	velocity.z = lerp(velocity.z, 0.0, delta * 1.5)
	if mesh:
		mesh.rotate_x(crash_rot_speed.x * delta)
		mesh.rotate_y(crash_rot_speed.y * delta)
		mesh.rotate_z(crash_rot_speed.z * delta)


func _finish_death() -> void:
	if death_completed:
		return
	death_completed = true
	_spawn_explosion()
	if game_state:
		game_state.register_kill(5)
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system and score_system.has_method("add_kill_reward"):
		score_system.add_kill_reward()
	_spawn_xp_orb()
	_maybe_drop_shard()
	# Check for vampire healing
	_check_vampire_heal()
	queue_free()


func _check_vampire_heal() -> void:
	# Check if any weapon has vampire enabled and this enemy was marked
	var player := _find_player()
	if not player:
		return
	var weapon_system := get_node_or_null("/root/WeaponSystem")
	if not weapon_system:
		return
	var current_weapon_name: String = weapon_system.current_weapon
	var weapon_node: Node = null
	if player.has_method("get_weapon_node"):
		weapon_node = player.get_weapon_node(current_weapon_name)
	if weapon_node and weapon_node.has_method("_check_vampire_kill"):
		weapon_node._check_vampire_kill(self)


func _find_player() -> CharacterBody3D:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0]


func _spawn_explosion() -> void:
	var parent := get_tree().current_scene if get_tree() and get_tree().current_scene else get_tree().root
	if not parent:
		return
	var explosion_pos := global_transform.origin
	var particles := GPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	particles.draw_passes = 1
	particles.draw_pass_1 = quad
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3(0, -9.0, 0)
	material.initial_velocity_min = 10.0
	material.initial_velocity_max = 24.0
	material.color = Color(1.0, 0.5, 0.25, 1.0)
	material.angular_velocity_min = -6.0
	material.angular_velocity_max = 6.0
	material.scale_min = 0.9
	material.scale_max = 2.2
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 0.3
	var explosion_material := StandardMaterial3D.new()
	explosion_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	explosion_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	explosion_material.albedo_color = Color(1.0, 0.5, 0.25, 1.0)
	explosion_material.emission_enabled = true
	explosion_material.emission = Color(1.5, 0.6, 0.3, 1.0)
	explosion_material.emission_energy_multiplier = 2.0
	particles.amount = 110
	particles.one_shot = true
	particles.lifetime = 0.75
	particles.process_material = material
	particles.material_override = explosion_material
	parent.add_child(particles)
	particles.global_transform.origin = explosion_pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)

	var glow := OmniLight3D.new()
	glow.light_energy = 3.5
	glow.omni_range = 8.0
	parent.add_child(glow)
	glow.global_transform.origin = explosion_pos
	var tree := get_tree()
	if tree:
		var tween := tree.create_tween()
		tween.tween_property(glow, "light_energy", 0.0, 0.35)
		tween.finished.connect(glow.queue_free)

	var shock_ring := MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.2
	ring_mesh.bottom_radius = 0.2
	ring_mesh.height = 0.04
	shock_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.5, 0.3, 1.0)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.4, 0.2, 0.6)
	shock_ring.material_override = ring_mat
	parent.add_child(shock_ring)
	shock_ring.rotation_degrees.x = 90
	shock_ring.global_transform.origin = explosion_pos + Vector3(0, 0.05, 0)
	if tree:
		var ring_tween := tree.create_tween()
		ring_tween.tween_property(shock_ring, "scale", Vector3.ONE * 8.0, 0.65)
		ring_tween.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.65)
		ring_tween.finished.connect(shock_ring.queue_free)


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
	if not is_inside_tree():
		return
	if not SHARD_SCENE:
		print("[Drone] SHARD_SCENE is null!")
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
	if not scene:
		scene = get_tree().root
	if not scene:
		return
	var spawn_transform := shard.transform
	spawn_transform.origin = global_transform.origin
	shard.transform = spawn_transform
	scene.add_child(shard)
	print("[Drone] Dropped shard at ", shard.global_transform.origin)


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
