extends CharacterBody3D

@export_range(0.0, 40.0, 0.1) var walk_speed := 8.0
@export_range(0.0, 50.0, 0.1) var sprint_speed := 14.0
@export_range(0.0, 60.0, 0.1) var slide_speed := 18.0
@export_range(0.0, 100.0, 0.1) var acceleration := 18.0
@export_range(0.0, 30.0, 0.1) var air_control := 6.0
@export_range(0.0, 50.0, 0.1) var deceleration := 20.0
@export var jump_force := 6.0
@export var double_jump_force := 5.5
@export var jump_buffer_time := 0.18
@export var coyote_time := 0.15
@export var slide_duration := 0.6
@export var slide_height := 0.9
@export var wall_run_gravity_scale := 0.25
@export var wall_run_duration := 1.1
@export var wall_run_jump_force := 7.0
@export var headbob_frequency := 7.0
@export var headbob_amplitude := 0.035
@export var camera_jitter_interval := 0.08
@export var camera_jitter_amount := 0.25
@export_file("*.tscn") var pistol_scene_path := "res://scenes/player/arms/Pistol.tscn"
@export_file("*.tscn") var shotgun_scene_path := "res://scenes/player/arms/Shotgun.tscn"
@export_file("*.tscn") var smg_scene_path := "res://scenes/player/arms/SMG.tscn"
@export_file("*.tscn") var railgun_scene_path := ""
@export var max_health := 100.0
@export var health_regen_delay := 2.0

const BOOMERANG_SCENE := preload("res://scenes/passives/BoomerangProjectile.tscn")

var gravity := 9.81

@onready var head: Node3D = $Head
@onready var arms: Node3D = $Head/Arms
@onready var player_camera: Camera3D = $Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ground_check: RayCast3D = $GroundCheck
@onready var wall_check_left: RayCast3D = $WallCheckLeft
@onready var wall_check_right: RayCast3D = $WallCheckRight
@onready var game_state: GameStateController = get_node("/root/GameState") as GameStateController

@export var look_sensitivity := 0.25
var yaw := 0.0
var pitch := 0.0
var slide_timer := 0.0
var is_sliding := false
var default_height := 1.8
var slide_particles: GPUParticles3D = null
var dash_enabled := false
var dash_level := 0
var dash_cooldown := 5.0  # Base cooldown
var dash_timer := 0.0
var is_dashing := false
var dash_duration := 0.2
var dash_distance := 8.0
var dash_direction := Vector3.ZERO
var invincibility_timer := 0.0
var dash_particles: GPUParticles3D = null
const BASE_JUMPS := 2
var jumps_available := BASE_JUMPS
var bonus_jumps := 0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var wall_run_timer := 0.0
var wall_normal := Vector3.ZERO
var headbob_t := 0.0
var camera_base_pos := Vector3.ZERO
var jitter_timer := 0.0
var camera_jitter_offset := Vector2.ZERO
var camera_tilt := 0.0
var hit_shake_amount := 0.0
var hit_shake_decay := 8.0
var hit_flash_timer := 0.0
var hit_flash_duration := 0.3
var hit_flash_overlay: ColorRect = null
var weapon: Node = null
var weapon_nodes: Dictionary = {}
var health := 0.0
var health_regen_rate := 0.0
var health_regen_cooldown := 0.0
var xp_pull_range := 0.0
var is_paused := false
var ammo_display: Node = null
var health_display: Node = null
@onready var settings := get_node("/root/Settings")
@onready var upgrade_handler = $UpgradeHandler

var boomerang_enabled := false
var boomerang_cooldown := 6.0
var boomerang_timer := 0.0
var boomerang_level := 0

var pulse_enabled := false
var pulse_cooldown := 7.0
var pulse_timer := 0.0
var pulse_damage := 24.0
var pulse_radius := 5.5

# Movement improvements
var stored_horizontal_velocity := Vector3.ZERO  # Store velocity for momentum conservation
var speed_lines_particles: GPUParticles3D = null
var base_fov := 75.0  # Base FOV from settings
var was_on_floor_last_frame := false
var landing_velocity := 0.0  # Track landing velocity for bunny hopping
var footstep_player: AudioStreamPlayer3D = null
var footstep_timer: float = 0.0
var footstep_interval_base: float = 0.35  # Faster base step rate to better match run speed
var jump_player: AudioStreamPlayer3D = null


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	randomize()
	add_to_group("player")
	if upgrade_handler:
		upgrade_handler.player = self
	if settings:
		settings.settings_changed.connect(_on_settings_changed)
	_prepare_weapon_instances()
	# Verify arms content and ensure a visible weapon exists
	if is_instance_valid(arms):
		var names: Array[String] = []
		for c in arms.get_children():
			names.append(c.name)
		print("[Player] Arms has ", arms.get_child_count(), " children: ", ", ".join(names))
		# If nothing prepared, hard-load pistol
		if arms.get_child_count() == 0:
			var pistol_scene: PackedScene = null
			if ResourceLoader.exists(pistol_scene_path):
				pistol_scene = ResourceLoader.load(pistol_scene_path)
			if pistol_scene:
				var pistol_inst := pistol_scene.instantiate()
				pistol_inst.name = "Pistol"
				arms.add_child(pistol_inst)
				weapon_nodes["pistol"] = pistol_inst
				print("[Player] Hard-loaded pistol at runtime from ", pistol_scene_path)
		else:
			push_warning("[Player] Arms node missing in scene; weapons cannot be shown")
	_cache_ui_refs()
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity", gravity)
	if collision_shape.shape is CapsuleShape3D:
		default_height = collision_shape.shape.height
	camera_base_pos = player_camera.position
	yaw = rotation.y
	pitch = head.rotation.x
	health = max_health
	base_fov = settings.fov if settings else 75.0
	was_on_floor_last_frame = is_on_floor()
	var meta := get_node_or_null("/root/MetaProgression")
	if meta:
		var hp_bonus: float = meta.get_bonus_health()
		if hp_bonus > 0.0:
			add_max_health(hp_bonus)
		var pull_bonus: float = meta.get_bonus_pull_range()
		if pull_bonus > 0.0:
			add_xp_pull_range(pull_bonus)
	var weapon_system := get_node_or_null("/root/WeaponSystem")
	var weapon_name := "pistol"
	if weapon_system:
		weapon_name = weapon_system.current_weapon
	_load_weapon(weapon_name)
	_create_footstep_player()
	_create_jump_player()
	if game_state and not game_state.run_started.is_connected(_on_run_started):
		game_state.run_started.connect(_on_run_started)
	_on_settings_changed()
	_update_health_display()


func _on_run_started() -> void:
	health = max_health


func _load_weapon(weapon_name: String = "pistol") -> void:
	if weapon_nodes.is_empty():
		_prepare_weapon_instances()
	if not weapon_nodes.has(weapon_name):
		push_warning("Weapon '%s' not prepared" % weapon_name)
		return
	for node in weapon_nodes.values():
		if node:
			node.visible = false
	weapon = weapon_nodes[weapon_name]
	if weapon:
		weapon.visible = true
	var weapon_system := get_node_or_null("/root/WeaponSystem")
	if weapon_system and weapon_system.has_method("set_weapon"):
		weapon_system.set_weapon(weapon_name)


func _get_weapon_scene_path(weapon_name: String) -> String:
	match weapon_name:
		"shotgun":
			return shotgun_scene_path
		"smg":
			return smg_scene_path
		"rail":
			return railgun_scene_path
		_:
			return pistol_scene_path


func swap_weapon(weapon_name: String) -> void:
	_load_weapon(weapon_name)


func _prepare_weapon_instances() -> void:
	if not is_instance_valid(arms):
		push_warning("[Player] Arms node missing - cannot prepare weapons")
		return
	var definitions := {
		"pistol": pistol_scene_path,
		"shotgun": shotgun_scene_path,
		"smg": smg_scene_path
	}
	for weapon_name in definitions.keys():
		if weapon_nodes.has(weapon_name):
			continue
		var path: String = definitions.get(weapon_name, "")
		if not path or not ResourceLoader.exists(path):
			push_warning("[Player] Weapon path missing in export: %s -> %s" % [weapon_name, path])
			continue
		var scene: PackedScene = ResourceLoader.load(path)
		if not scene:
			push_warning("[Player] Failed to load scene: %s" % path)
			continue
		var instance := scene.instantiate()
		instance.name = weapon_name.capitalize()
		instance.visible = false
		arms.add_child(instance)
		weapon_nodes[weapon_name] = instance
		print("[Player] Prepared weapon:", weapon_name, "from", path)


func get_weapon_node(weapon_name: String) -> Node:
	return weapon_nodes.get(weapon_name)


func get_upgrade_list() -> Array:
	if upgrade_handler and upgrade_handler.has_method("get_applied_upgrades"):
		return upgrade_handler.get_applied_upgrades()
	return []


func _cache_ui_refs() -> void:
	var scene := get_tree().current_scene
	if scene:
		ammo_display = scene.get_node_or_null("AmmoDisplay")
		health_display = scene.get_node_or_null("HPBar")


func _update_ammo_display() -> void:
	if not ammo_display or not ammo_display.has_method("set_ammo"):
		return
	var state := {"current": -1, "max": -1, "reloading": false}
	if weapon and weapon.has_method("get_ammo_state"):
		state = weapon.get_ammo_state()
	var current := int(state.get("current", -1))
	var maximum := int(state.get("max", -1))
	var reloading := bool(state.get("reloading", false))
	ammo_display.set_ammo(current, maximum, reloading)


func _update_health_display() -> void:
	if not health_display or not health_display.has_method("set_health"):
		return
	health_display.set_health(health, max_health)


func _update_passive_abilities(delta: float) -> void:
	if boomerang_enabled:
		boomerang_timer -= delta
		if boomerang_timer <= 0.0:
			_spawn_boomerang()
			boomerang_timer = boomerang_cooldown

	if pulse_enabled:
		pulse_timer -= delta
		if pulse_timer <= 0.0:
			_emit_pulse()
			pulse_timer = pulse_cooldown


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative)
	elif event.is_action_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	elif event.is_action_pressed("slide"):
		_start_slide()
	elif dash_enabled and (event.is_action_pressed("dash") or event.is_action_pressed("sprint")):
		_trigger_dash()
	elif event.is_action_pressed("ui_cancel"):
		# Toggle pause menu (when paused, Player._input() won't be called, so menu handles ESC)
		# Prevent double-processing by checking if we're already processing this
		if get_tree().paused:
			return  # If already paused, menu handles ESC
		_toggle_pause()
	elif event.is_action_pressed("reload"):
		_manual_reload()


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	var input_dir := _get_input_direction()
	_handle_dash(delta)
	if not is_dashing:
		_apply_gravity(delta)
		_handle_wall_run(delta)
		_move_player(input_dir, delta)
		_handle_jumping()
		apply_sliding(delta)
	move_and_slide()
	_update_camera_effects(delta)
	_update_slide_visuals(delta)
	_update_speed_lines(delta)
	_update_footsteps(delta)
	_handle_combat()
	_apply_health_regen(delta)
	_update_passive_abilities(delta)
	_update_ammo_display()
	_update_health_display()


func _update_timers(delta: float) -> void:
	if coyote_timer > 0.0:
		coyote_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if wall_run_timer > 0.0:
		wall_run_timer -= delta
	if slide_timer > 0.0:
		slide_timer -= delta
	else:
		_stop_slide()
	if dash_timer > 0.0:
		dash_timer -= delta
	if invincibility_timer > 0.0:
		invincibility_timer -= delta
	jitter_timer -= delta
	if health_regen_cooldown > 0.0:
		health_regen_cooldown = max(0.0, health_regen_cooldown - delta)


func _get_input_direction() -> Vector3:
	var input_dir := Vector3.ZERO
	if Input.is_action_pressed("move_forward"):
		input_dir -= transform.basis.z
	if Input.is_action_pressed("move_back"):
		input_dir += transform.basis.z
	if Input.is_action_pressed("move_left"):
		input_dir -= transform.basis.x
	if Input.is_action_pressed("move_right"):
		input_dir += transform.basis.x
	return input_dir.normalized()


func _move_player(input_dir: Vector3, delta: float) -> void:
	# Player always runs (sprint speed)
	var target_speed := sprint_speed
	if is_sliding:
		target_speed = slide_speed

	var desired_velocity := input_dir * target_speed
	var current_accel := acceleration if is_on_floor() else air_control
	
	# Momentum conservation: preserve horizontal velocity when jumping
	if is_on_floor():
		# On ground - normal acceleration
		if desired_velocity.length() > 0.0:
			velocity.x = lerp(velocity.x, desired_velocity.x, current_accel * delta)
			velocity.z = lerp(velocity.z, desired_velocity.z, current_accel * delta)
			# Store velocity for momentum preservation
			stored_horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
		elif not is_sliding:
			velocity.x = lerp(velocity.x, 0.0, deceleration * delta)
			velocity.z = lerp(velocity.z, 0.0, deceleration * delta)
			stored_horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
	else:
		# In air - preserve momentum but allow air control
		var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)
		var speed := horizontal_velocity.length()
		
		if desired_velocity.length() > 0.0:
			# Allow air strafing - slight speed gain when turning
			var input_speed := desired_velocity.length()
			var current_speed := speed
			
			# Preserve velocity direction if no input change, otherwise allow steering
			var velocity_direction := horizontal_velocity.normalized() if speed > 0.1 else desired_velocity.normalized()
			var input_direction := desired_velocity.normalized()
			
			# Blend between preserving momentum and input direction
			var target_direction := velocity_direction.lerp(input_direction, air_control * delta * 0.5).normalized()
			
			# Preserve speed but allow slight gain from air strafing
			var target_speed_preserved: float = max(current_speed, input_speed * 0.95)
			velocity.x = target_direction.x * target_speed_preserved
			velocity.z = target_direction.z * target_speed_preserved
		else:
			# No input - preserve momentum
			velocity.x = stored_horizontal_velocity.x
			velocity.z = stored_horizontal_velocity.z


func _apply_gravity(delta: float) -> void:
	# Check for landing (was in air, now on ground)
	var just_landed := not was_on_floor_last_frame and is_on_floor()
	
	if is_on_floor():
		# Bunny hop: small speed boost when landing while moving fast
		if just_landed and landing_velocity > 10.0:
			var horizontal_vel := Vector3(velocity.x, 0, velocity.z)
			if horizontal_vel.length() > 0.1:
				var boost_multiplier := 1.08  # 8% speed boost on landing
				velocity.x *= boost_multiplier
				velocity.z *= boost_multiplier
				stored_horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
		
		velocity.y = -0.1
		coyote_timer = coyote_time
		jumps_available = BASE_JUMPS + bonus_jumps
		landing_velocity = Vector3(velocity.x, 0, velocity.z).length()
	else:
		var gravity_scale := wall_run_gravity_scale if wall_run_timer > 0.0 else 1.0
		velocity.y -= gravity * gravity_scale * delta
		# Track velocity for landing
		landing_velocity = Vector3(velocity.x, 0, velocity.z).length()
	
	was_on_floor_last_frame = is_on_floor()


func _handle_jumping() -> void:
	if jump_buffer_timer <= 0.0:
		return

	if is_on_floor() or coyote_timer > 0.0:
		# Slide jump boost: extra forward boost when jumping from slide
		if is_sliding:
			var forward_dir := -transform.basis.z
			var slide_speed := Vector3(velocity.x, 0, velocity.z).length()
			_perform_jump(jump_force)
			# Add forward boost based on slide speed
			var boost: Vector3 = forward_dir * max(5.0, slide_speed * 0.4)
			velocity.x += boost.x
			velocity.z += boost.z
			stored_horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
		else:
			_perform_jump(jump_force)
	elif wall_run_timer > 0.0:
		_perform_wall_jump()
	elif jumps_available > 0:
		_perform_double_jump()


func _perform_jump(force: float) -> void:
	# Momentum conservation: preserve horizontal velocity when jumping
	velocity.y = force
	# Horizontal velocity is already preserved from _move_player's momentum system
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	jumps_available = max(jumps_available - 1, 0)
	_play_jump_sound()


func _perform_double_jump() -> void:
	velocity.y = double_jump_force
	jumps_available -= 1
	jump_buffer_timer = 0.0
	if upgrade_handler:
		upgrade_handler.on_double_jump()
	_play_jump_sound()


func _perform_wall_jump() -> void:
	# Wall jump boost - improved horizontal launch
	velocity = velocity.slide(wall_normal)
	velocity += wall_normal * 8.0  # Increased from 6.0
	velocity.y = wall_run_jump_force
	# Preserve forward momentum
	var forward_velocity := -transform.basis.z * Vector3(velocity.x, 0, velocity.z).length()
	velocity.x += forward_velocity.x * 0.3
	velocity.z += forward_velocity.z * 0.3
	stored_horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
	wall_run_timer = 0.0
	is_sliding = false
	jump_buffer_timer = 0.0
	_play_jump_sound()


func _handle_wall_run(delta: float) -> void:
	if is_on_floor():
		wall_run_timer = 0.0
		return

	var left_hit := wall_check_left.is_colliding()
	var right_hit := wall_check_right.is_colliding()
	var wanted := Input.is_action_pressed("wallrun") or Input.is_action_pressed("sprint")

	if wanted and (left_hit or right_hit):
		var ray := wall_check_left if left_hit else wall_check_right
		wall_normal = ray.get_collision_normal()
		wall_run_timer = wall_run_duration
		velocity = velocity.slide(wall_normal)
		velocity.y = max(velocity.y, -1.0)
	else:
		wall_run_timer = max(wall_run_timer - delta, 0.0)


func _start_slide() -> void:
	if is_sliding or not is_on_floor():
		return
	is_sliding = true
	slide_timer = slide_duration
	if collision_shape.shape is CapsuleShape3D:
		var shape := collision_shape.shape
		shape.height = slide_height
		shape.radius *= 1.0
	# Improved slide: boost based on current velocity (momentum transfer)
	var current_speed := Vector3(velocity.x, 0, velocity.z).length()
	var forward_dir := -transform.basis.z
	if current_speed > 0.1:
		# Preserve and boost existing momentum
		var existing_forward: float = forward_dir.dot(Vector3(velocity.x, 0, velocity.z).normalized())
		var boost: float = max(6.0, current_speed * 0.5) * max(0.3, existing_forward)
		velocity += forward_dir * boost
	else:
		# No momentum - standard boost
		velocity += forward_dir * 6.0


func _stop_slide() -> void:
	if not is_sliding:
		return
	is_sliding = false
	if collision_shape.shape is CapsuleShape3D:
		var shape := collision_shape.shape
		shape.height = default_height
	# Momentum transfer: preserve slide velocity when exiting slide
	var slide_velocity := Vector3(velocity.x, 0, velocity.z)
	if slide_velocity.length() > sprint_speed:
		# If we're moving faster than sprint speed, preserve most of it
		var preserved_speed := slide_velocity.length() * 0.75
		slide_velocity = slide_velocity.normalized() * preserved_speed
		velocity.x = slide_velocity.x
		velocity.z = slide_velocity.z
		stored_horizontal_velocity = slide_velocity


func apply_sliding(delta: float) -> void:
	if not is_sliding:
		return
	var drag := 6.0
	velocity.x = lerp(velocity.x, 0.0, drag * delta)
	velocity.z = lerp(velocity.z, 0.0, drag * delta)


func _handle_dash(delta: float) -> void:
	if not dash_enabled:
		return
	
	if is_dashing:
		var dash_speed := dash_distance / 0.2  # Use fixed duration for speed calculation
		velocity = dash_direction * dash_speed
		velocity.y = 0  # Keep dash horizontal
		invincibility_timer = 0.2  # Full dash duration for invincibility
		dash_duration -= delta
		if dash_duration <= 0.0:
			is_dashing = false
			dash_duration = 0.2  # Reset for next dash
			_stop_dash_visuals()


func _trigger_dash() -> void:
	if not dash_enabled:
		return
	if is_dashing:
		return
	if dash_timer > 0.0:
		return
	
	# Get dash direction from input
	var input_dir := _get_input_direction()
	if input_dir.length() < 0.1:
		# No input - dash forward
		dash_direction = -transform.basis.z.normalized()
	else:
		dash_direction = input_dir.normalized()
	
	is_dashing = true
	dash_timer = dash_cooldown
	dash_duration = 0.2
	_start_dash_visuals()


func _start_dash_visuals() -> void:
	if not is_inside_tree():
		return
	
	# Create dash trail particles
	if not dash_particles:
		dash_particles = GPUParticles3D.new()
		dash_particles.amount = 50
		dash_particles.lifetime = 0.3
		dash_particles.one_shot = false
		dash_particles.emitting = true
		
		var quad := QuadMesh.new()
		quad.size = Vector2(0.2, 0.5)
		dash_particles.draw_passes = 1
		dash_particles.draw_pass_1 = quad
		
		var mat := ParticleProcessMaterial.new()
		mat.gravity = Vector3(0, -2.0, 0)
		mat.initial_velocity_min = 1.0
		mat.initial_velocity_max = 3.0
		mat.direction = Vector3(0, -1, 0)
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		mat.emission_box_extents = Vector3(0.3, 0.5, 0.3)
		mat.scale_min = 0.3
		mat.scale_max = 0.6
		mat.color = Color(0.3, 0.6, 1.0, 0.8)
		
		var particle_material := StandardMaterial3D.new()
		particle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		particle_material.albedo_color = Color(0.3, 0.6, 1.0, 0.8)
		particle_material.emission_enabled = true
		particle_material.emission = Color(0.5, 0.8, 1.2, 1.0)
		particle_material.emission_energy_multiplier = 2.0
		
		dash_particles.process_material = mat
		dash_particles.material_override = particle_material
		add_child(dash_particles)
	
	dash_particles.emitting = true


func _stop_dash_visuals() -> void:
	if dash_particles:
		dash_particles.emitting = false


func _update_slide_visuals(delta: float) -> void:
	if is_sliding:
		if not slide_particles:
			_create_slide_particles()
		if slide_particles:
			slide_particles.global_transform.origin = global_transform.origin + Vector3(0, 0.1, 0)
			slide_particles.emitting = true
	else:
		if slide_particles:
			slide_particles.emitting = false


func _update_speed_lines(delta: float) -> void:
	# Show speed lines only when dashing
	if is_dashing and dash_enabled:
		if not speed_lines_particles:
			_create_speed_lines()
		if speed_lines_particles:
			speed_lines_particles.global_transform.origin = global_transform.origin
			speed_lines_particles.emitting = true
			speed_lines_particles.amount = 40  # Fixed amount for dash
			# Update direction based on dash direction
			if dash_direction.length() > 0.1:
				# Rotate particles to emit backward from dash direction
				var backward_dir: Vector3 = -dash_direction.normalized()
				speed_lines_particles.rotation.y = atan2(backward_dir.x, backward_dir.z)
	else:
		if speed_lines_particles:
			speed_lines_particles.emitting = false


func _create_speed_lines() -> void:
	if not is_inside_tree():
		return
	
	speed_lines_particles = GPUParticles3D.new()
	speed_lines_particles.amount = 30
	speed_lines_particles.lifetime = 0.4
	speed_lines_particles.one_shot = false
	speed_lines_particles.emitting = false
	
	var quad := QuadMesh.new()
	quad.size = Vector2(0.1, 0.8)
	speed_lines_particles.draw_passes = 1
	speed_lines_particles.draw_pass_1 = quad
	
	var mat := ParticleProcessMaterial.new()
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 20.0
	mat.initial_velocity_max = 40.0
	mat.direction = Vector3.BACK  # Emit backward (opposite to movement)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.4, 1.0, 0.3)
	mat.scale_min = 0.3
	mat.scale_max = 0.6
	mat.color = Color(0.5, 0.7, 1.0, 0.6)  # Light blue
	
	var particle_material := StandardMaterial3D.new()
	particle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.albedo_color = Color(0.5, 0.7, 1.0, 0.6)
	particle_material.emission_enabled = true
	particle_material.emission = Color(0.6, 0.8, 1.2, 1.0)
	particle_material.emission_energy_multiplier = 1.5
	
	speed_lines_particles.process_material = mat
	speed_lines_particles.material_override = particle_material
	add_child(speed_lines_particles)


func _create_slide_particles() -> void:
	if not is_inside_tree():
		return
	
	slide_particles = GPUParticles3D.new()
	slide_particles.amount = 30
	slide_particles.lifetime = 0.5
	slide_particles.one_shot = false
	slide_particles.emitting = false
	
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.3)
	slide_particles.draw_passes = 1
	slide_particles.draw_pass_1 = quad
	
	var mat := ParticleProcessMaterial.new()
	mat.gravity = Vector3(0, -4.0, 0)
	mat.initial_velocity_min = 2.0
	mat.initial_velocity_max = 5.0
	mat.direction = Vector3(0, 1, 0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.4, 0.1, 0.6)
	mat.scale_min = 0.2
	mat.scale_max = 0.4
	mat.color = Color(0.7, 0.7, 0.7, 0.6)
	
	var particle_material := StandardMaterial3D.new()
	particle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.albedo_color = Color(0.7, 0.7, 0.7, 0.6)
	particle_material.emission_enabled = true
	particle_material.emission = Color(0.9, 0.9, 0.9, 0.8)
	particle_material.emission_energy_multiplier = 1.5
	
	slide_particles.process_material = mat
	slide_particles.material_override = particle_material
	add_child(slide_particles)


func _create_footstep_player() -> void:
	if not is_inside_tree():
		return
	if footstep_player and is_instance_valid(footstep_player):
		return
	footstep_player = AudioStreamPlayer3D.new()
	footstep_player.name = "FootstepPlayer"
	footstep_player.stream = preload("res://assets/sound/footstep.wav")
	footstep_player.autoplay = false
	footstep_player.unit_size = 1.0
	footstep_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	footstep_player.max_distance = 30.0
	footstep_player.bus = "SFX"
	# Attach to head so sound follows the player
	if head and is_instance_valid(head):
		head.add_child(footstep_player)
	else:
		add_child(footstep_player)


func _create_jump_player() -> void:
	if not is_inside_tree():
		return
	if jump_player and is_instance_valid(jump_player):
		return
	jump_player = AudioStreamPlayer3D.new()
	jump_player.name = "JumpPlayer"
	jump_player.stream = preload("res://assets/sound/jump.wav")
	jump_player.autoplay = false
	jump_player.unit_size = 1.0
	jump_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	jump_player.max_distance = 30.0
	jump_player.bus = "SFX"
	if head and is_instance_valid(head):
		head.add_child(jump_player)
	else:
		add_child(jump_player)


func _play_jump_sound() -> void:
	if not jump_player or not is_inside_tree():
		return
	jump_player.pitch_scale = 1.0 + randf_range(-0.05, 0.05)
	jump_player.play()


func _update_footsteps(delta: float) -> void:
	if not footstep_player or not is_inside_tree():
		return

	# Conditions to play footsteps:
	# - On floor
	# - Not sliding or dashing
	# - Moving horizontally
	var horizontal_speed := Vector3(velocity.x, 0.0, velocity.z).length()
	var moving := horizontal_speed > 0.5
	var can_play := is_on_floor() and moving and not is_sliding and not is_dashing

	if not can_play:
		footstep_timer = 0.0
		return

	# Scale interval by speed so faster movement = faster steps
	var speed_ratio: float = clamp(horizontal_speed / sprint_speed, 0.5, 2.5)
	var current_interval: float = footstep_interval_base / speed_ratio

	footstep_timer -= delta
	if footstep_timer <= 0.0:
		# Slight random pitch variation for less repetition
		footstep_player.pitch_scale = 0.9 + randf_range(-0.06, 0.06)  # Slightly lower and tighter pitch range
		footstep_player.play()
		footstep_timer = current_interval


func enable_dash() -> void:
	dash_enabled = true
	dash_level = 1


func reduce_dash_cooldown(reduction: float = 1.0) -> void:
	dash_level += 1
	dash_cooldown = max(0.5, dash_cooldown - reduction)  # Min 0.5 second cooldown


func _update_camera_effects(delta: float) -> void:
	var speed := Vector3(velocity.x, 0, velocity.z).length()
	
	# Dynamic FOV based on speed
	if settings:
		var max_fov_boost: float = 15.0  # Max FOV increase at high speed
		var speed_ratio: float = clamp(speed / (sprint_speed * 1.5), 0.0, 1.0)
		var target_fov: float = base_fov + (speed_ratio * max_fov_boost)
		player_camera.fov = lerp(player_camera.fov, target_fov, delta * 8.0)
	
	# Headbob based on speed
	if speed > 0.1 and is_on_floor():
		headbob_t += delta * headbob_frequency * (speed / sprint_speed)
	else:
		headbob_t = lerp(headbob_t, 0.0, delta * 5.0)
	var bob_offset := Vector3(0, sin(headbob_t) * headbob_amplitude, 0)
	player_camera.position = camera_base_pos + bob_offset

	# Enhanced camera tilt - also tilt based on strafing
	var tilt_target := 0.0
	if wall_run_timer > 0.0:
		var side := -1.0 if wall_check_left.is_colliding() else 1.0
		tilt_target = side * 6.0
	else:
		# Strafe tilt - slight tilt when moving sideways at speed
		var input_dir := _get_input_direction()
		var right_input := transform.basis.x.dot(input_dir)
		if abs(right_input) > 0.3 and speed > 5.0:
			tilt_target = right_input * 2.0  # Tilt in direction of strafe
	camera_tilt = lerp(camera_tilt, tilt_target, delta * 8.0)

	if jitter_timer <= 0.0:
		camera_jitter_offset = Vector2(
			deg_to_rad(randf_range(-camera_jitter_amount, camera_jitter_amount)),
			deg_to_rad(randf_range(-camera_jitter_amount, camera_jitter_amount))
		)
		jitter_timer = camera_jitter_interval
	else:
		camera_jitter_offset = camera_jitter_offset.lerp(Vector2.ZERO, delta * 5.0)
	
	# Apply hit shake
	if hit_shake_amount > 0.0:
		hit_shake_amount = max(0.0, hit_shake_amount - hit_shake_decay * delta)
		var shake_offset := Vector2(
			randf_range(-hit_shake_amount, hit_shake_amount),
			randf_range(-hit_shake_amount, hit_shake_amount)
		)
		camera_jitter_offset += shake_offset
	
	# Update hit flash timer and overlay
	if hit_flash_timer > 0.0:
		hit_flash_timer = max(0.0, hit_flash_timer - delta)
		_update_hit_flash()
	else:
		if hit_flash_overlay:
			hit_flash_overlay.color = Color(1.0, 0.0, 0.0, 0.0)

	player_camera.rotation.x = pitch + camera_jitter_offset.y
	player_camera.rotation.z = deg_to_rad(camera_tilt) + camera_jitter_offset.x * 0.5


func _handle_combat() -> void:
	if weapon and Input.is_action_pressed("fire"):
		if weapon.has_method("trigger_fire"):
			weapon.trigger_fire(player_camera.global_transform)


func _apply_health_regen(delta: float) -> void:
	if health_regen_rate <= 0.0:
		return
	if health_regen_cooldown > 0.0:
		return
	if health >= max_health:
		return
	health = min(max_health, health + health_regen_rate * delta)


func _rotate_camera(relative: Vector2) -> void:
	yaw -= relative.x * look_sensitivity * 0.002
	pitch -= relative.y * look_sensitivity * 0.002
	pitch = clamp(pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
	rotation.y = yaw
	head.rotation.x = pitch


func apply_damage(amount: float, damage_source: Node3D = null) -> void:
	# Check invincibility frames (dashing or other invincibility)
	if invincibility_timer > 0.0:
		return
	health -= amount
	health_regen_cooldown = health_regen_delay
	
	# Apply knockback
	var knockback_direction := Vector3.ZERO
	if damage_source and is_instance_valid(damage_source):
		# Knock back away from damage source
		knockback_direction = (global_transform.origin - damage_source.global_transform.origin).normalized()
		knockback_direction.y = 0.0  # Keep it horizontal
	else:
		# Random direction if no source
		knockback_direction = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	
	var knockback_force := 4.5
	velocity += knockback_direction * knockback_force
	
	# Apply screen shake
	hit_shake_amount = 0.15
	hit_flash_timer = hit_flash_duration
	
	# Spawn hit effect
	_spawn_hit_feedback(damage_source)
	
	if health <= 0.0:
		if game_state:
			game_state.notify_player_death()
		queue_free()
	_update_health_display()


func set_hit_flash_overlay(overlay: ColorRect) -> void:
	hit_flash_overlay = overlay


func _update_hit_flash() -> void:
	if not hit_flash_overlay:
		return
	# Calculate alpha based on remaining timer (fade out)
	var alpha := (hit_flash_timer / hit_flash_duration) * 0.4  # Max 40% opacity
	hit_flash_overlay.color = Color(1.0, 0.0, 0.0, alpha)


func _spawn_hit_feedback(damage_source: Node3D = null) -> void:
	# Create a brief red flash/effect at camera
	if not player_camera or not is_inside_tree():
		return
	
	var parent := get_tree().current_scene if get_tree() and get_tree().current_scene else get_tree().root
	if not parent:
		return
	
	# Flash particles at camera
	var flash := GPUParticles3D.new()
	flash.amount = 30
	flash.one_shot = true
	flash.lifetime = 0.25
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.2)
	flash.draw_passes = 1
	flash.draw_pass_1 = quad
	var mat := ParticleProcessMaterial.new()
	mat.gravity = Vector3.ZERO
	mat.initial_velocity_min = 3.0
	mat.initial_velocity_max = 6.0
	mat.direction = Vector3.FORWARD
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.5, 0.5, 0.5)
	mat.scale_min = 0.3
	mat.scale_max = 0.6
	mat.color = Color(1.0, 0.2, 0.2, 0.8)
	flash.process_material = mat
	var flash_material := StandardMaterial3D.new()
	flash_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.albedo_color = Color(1.0, 0.3, 0.3, 0.8)
	flash_material.emission_enabled = true
	flash_material.emission = Color(1.5, 0.4, 0.4, 1.0)
	flash.material_override = flash_material
	parent.add_child(flash)
	flash.global_transform.origin = player_camera.global_transform.origin
	flash.emitting = true
	flash.finished.connect(flash.queue_free)
	
	# Brief red light flash
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.3, 0.3)
	light.light_energy = 3.0
	light.omni_range = 8.0
	parent.add_child(light)
	light.global_transform.origin = player_camera.global_transform.origin
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.2)
	tween.finished.connect(light.queue_free)


func collect_xp(amount: int) -> void:
	var level_system := get_node_or_null("/root/LevelSystem")
	if level_system:
		level_system.add_xp(amount)


func add_jump_bonus(amount: int) -> void:
	bonus_jumps += amount
	jumps_available = BASE_JUMPS + bonus_jumps


func apply_speed_multiplier(multiplier: float) -> void:
	walk_speed *= multiplier
	sprint_speed *= multiplier


func apply_slide_multiplier(multiplier: float) -> void:
	slide_speed *= multiplier


func improve_fire_rate(multiplier: float) -> void:
	if weapon and weapon.has_method("apply_fire_rate_multiplier"):
		weapon.apply_fire_rate_multiplier(multiplier)


func _manual_reload() -> void:
	if weapon and weapon.has_method("manual_reload"):
		weapon.manual_reload()


func add_max_health(amount: float) -> void:
	max_health += amount
	health = min(max_health, health + amount)
	_update_health_display()


func add_health_regen(amount: float) -> void:
	health_regen_rate += amount


func increase_acceleration(multiplier: float) -> void:
	acceleration *= multiplier


func increase_air_control(multiplier: float) -> void:
	air_control *= multiplier


func add_xp_pull_range(amount: float) -> void:
	xp_pull_range = max(0.0, xp_pull_range + amount)


func get_xp_pull_range() -> float:
	return xp_pull_range


func unlock_boomerang_passive() -> void:
	boomerang_level += 1
	if not boomerang_enabled:
		boomerang_enabled = true
		boomerang_cooldown = 6.0
		boomerang_timer = 0.4
	else:
		boomerang_cooldown = max(1.2, boomerang_cooldown * 0.85)


func unlock_pulse_nova() -> void:
	if not pulse_enabled:
		pulse_enabled = true
		pulse_timer = 1.0
	else:
		pulse_damage += 6.0
		pulse_radius = min(10.0, pulse_radius + 0.8)
		pulse_cooldown = max(2.0, pulse_cooldown * 0.88)


func _spawn_boomerang() -> void:
	if not BOOMERANG_SCENE:
		return
	var projectile := BOOMERANG_SCENE.instantiate()
	var parent := get_tree().current_scene
	if not parent:
		parent = get_tree().root
	if not parent:
		return
	parent.add_child(projectile)
	var origin := player_camera.global_transform.origin + (-player_camera.global_transform.basis.z * 0.6) + Vector3(0, -0.15, 0)
	var direction := -player_camera.global_transform.basis.z
	if projectile.has_method("launch"):
		projectile.launch(self, origin, direction)


func _emit_pulse() -> void:
	var enemies: Array = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var enemy_node := enemy as Node3D
		if enemy_node == null:
			continue
		var distance: float = enemy_node.global_transform.origin.distance_to(global_transform.origin)
		if distance <= pulse_radius and enemy_node.has_method("apply_damage"):
			enemy_node.apply_damage(pulse_damage)
	_spawn_pulse_fx()


func _spawn_pulse_fx() -> void:
	var parent := get_tree().current_scene if get_tree() and get_tree().current_scene else self
	if not parent:
		return
	var ring := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = pulse_radius
	mesh.bottom_radius = pulse_radius
	mesh.height = 0.05
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.9, 0.3, 0.5, 0.3)
	material.emission_enabled = true
	material.emission = Color(1.2, 0.4, 0.7)
	material.emission_energy_multiplier = 1.8
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	ring.mesh = mesh
	ring.rotation_degrees.x = 90
	parent.add_child(ring)
	ring.global_position = global_transform.origin + Vector3(0, 0.05, 0)
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 1.4, 0.4)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.4)
	tween.parallel().tween_property(material, "emission", Color(0.0, 0.0, 0.0), 0.4)
	tween.finished.connect(ring.queue_free)


func _on_settings_changed() -> void:
	if not settings:
		return
	look_sensitivity = settings.mouse_sensitivity
	if player_camera:
		player_camera.fov = settings.fov


func _toggle_pause() -> void:
	is_paused = not is_paused
	get_tree().paused = is_paused
	if is_paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_update_pause_menus()


func _update_pause_menus() -> void:
	var menus := get_tree().get_nodes_in_group("pause_menu")
	for menu in menus:
		if not menu.has_method("show_menu"):
			continue
		menu.show_menu(is_paused)
		if is_paused:
			menu.capture_player(self)


func _is_pause_menu_visible() -> bool:
	var menus := get_tree().get_nodes_in_group("pause_menu")
	for menu in menus:
		if menu is Control and menu.visible:
			return true
	return false
