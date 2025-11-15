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


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	randomize()
	add_to_group("player")
	if upgrade_handler:
		upgrade_handler.player = self
	if settings:
		settings.settings_changed.connect(_on_settings_changed)
	_prepare_weapon_instances()
	_cache_ui_refs()
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity", gravity)
	if collision_shape.shape is CapsuleShape3D:
		default_height = collision_shape.shape.height
	camera_base_pos = player_camera.position
	yaw = rotation.y
	pitch = head.rotation.x
	health = max_health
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


func _get_weapon_scene_path(name: String) -> String:
	match name:
		"shotgun":
			return shotgun_scene_path
		"smg":
			return smg_scene_path
		"rail":
			return railgun_scene_path
		_:
			return pistol_scene_path


func swap_weapon(name: String) -> void:
	_load_weapon(name)


func _prepare_weapon_instances() -> void:
	if not is_instance_valid(arms):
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
			continue
		var scene: PackedScene = ResourceLoader.load(path)
		if not scene:
			continue
		var instance := scene.instantiate()
		instance.name = weapon_name.capitalize()
		instance.visible = false
		arms.add_child(instance)
		weapon_nodes[weapon_name] = instance


func get_weapon_node(name: String) -> Node:
	return weapon_nodes.get(name)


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


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(event.relative)
	elif event.is_action_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	elif event.is_action_pressed("slide"):
		_start_slide()
	elif event.is_action_pressed("ui_cancel"):
		_toggle_pause()
	elif event.is_action_pressed("reload"):
		_manual_reload()


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	var input_dir := _get_input_direction()
	_apply_gravity(delta)
	_handle_wall_run(delta)
	_move_player(input_dir, delta)
	_handle_jumping()
	apply_sliding(delta)
	move_and_slide()
	_update_camera_effects(delta)
	_handle_combat()
	_apply_health_regen(delta)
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
	var target_speed := walk_speed
	if Input.is_action_pressed("sprint") and not is_sliding:
		target_speed = sprint_speed
	if is_sliding:
		target_speed = slide_speed

	var desired_velocity := input_dir * target_speed
	var current_accel := acceleration if is_on_floor() else air_control

	if desired_velocity.length() > 0.0:
		velocity.x = lerp(velocity.x, desired_velocity.x, current_accel * delta)
		velocity.z = lerp(velocity.z, desired_velocity.z, current_accel * delta)
	elif is_on_floor() and not is_sliding:
		velocity.x = lerp(velocity.x, 0.0, deceleration * delta)
		velocity.z = lerp(velocity.z, 0.0, deceleration * delta)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.1
		coyote_timer = coyote_time
		jumps_available = BASE_JUMPS + bonus_jumps
	else:
		var gravity_scale := wall_run_gravity_scale if wall_run_timer > 0.0 else 1.0
		velocity.y -= gravity * gravity_scale * delta


func _handle_jumping() -> void:
	if jump_buffer_timer <= 0.0:
		return

	if is_on_floor() or coyote_timer > 0.0:
		_perform_jump(jump_force)
	elif wall_run_timer > 0.0:
		_perform_wall_jump()
	elif jumps_available > 0:
		_perform_double_jump()


func _perform_jump(force: float) -> void:
	velocity.y = force
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	jumps_available = max(jumps_available - 1, 0)


func _perform_double_jump() -> void:
	velocity.y = double_jump_force
	jumps_available -= 1
	jump_buffer_timer = 0.0
	if upgrade_handler:
		upgrade_handler.on_double_jump()


func _perform_wall_jump() -> void:
	velocity = velocity.slide(wall_normal)
	velocity += wall_normal * 6.0
	velocity.y = wall_run_jump_force
	wall_run_timer = 0.0
	is_sliding = false
	jump_buffer_timer = 0.0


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
	velocity += -transform.basis.z * 4.0


func _stop_slide() -> void:
	if not is_sliding:
		return
	is_sliding = false
	if collision_shape.shape is CapsuleShape3D:
		var shape := collision_shape.shape
		shape.height = default_height


func apply_sliding(delta: float) -> void:
	if not is_sliding:
		return
	var drag := 6.0
	velocity.x = lerp(velocity.x, 0.0, drag * delta)
	velocity.z = lerp(velocity.z, 0.0, drag * delta)


func _update_camera_effects(delta: float) -> void:
	var speed := Vector3(velocity.x, 0, velocity.z).length()
	if speed > 0.1 and is_on_floor():
		headbob_t += delta * headbob_frequency * (speed / sprint_speed)
	else:
		headbob_t = lerp(headbob_t, 0.0, delta * 5.0)
	var bob_offset := Vector3(0, sin(headbob_t) * headbob_amplitude, 0)
	player_camera.position = camera_base_pos + bob_offset

	var tilt_target := 0.0
	if wall_run_timer > 0.0:
		var side := -1.0 if wall_check_left.is_colliding() else 1.0
		tilt_target = side * 6.0
	camera_tilt = lerp(camera_tilt, tilt_target, delta * 6.0)

	if jitter_timer <= 0.0:
		camera_jitter_offset = Vector2(
			deg_to_rad(randf_range(-camera_jitter_amount, camera_jitter_amount)),
			deg_to_rad(randf_range(-camera_jitter_amount, camera_jitter_amount))
		)
		jitter_timer = camera_jitter_interval
	else:
		camera_jitter_offset = camera_jitter_offset.lerp(Vector2.ZERO, delta * 5.0)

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


func apply_damage(amount: float) -> void:
	health -= amount
	health_regen_cooldown = health_regen_delay
	if health <= 0.0:
		if game_state:
			game_state.notify_player_death()
		queue_free()
	_update_health_display()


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
