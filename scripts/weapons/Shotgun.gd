extends Node3D

@export var pellet_count := 8
@export var spread_degrees := 7.0
@export var fire_cooldown := 0.9
@export var reload_time := 1.6
@export var magazine_size := 5
@export var pellet_damage := 12.0
@export var pellet_range := 60.0
@export var knockback_force := 8.0
@export var close_damage_multiplier := 1.5
@export var far_damage_multiplier := 0.4

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio

var _cooldown_timer := 0.0
var _reload_timer := 0.0
var _current_mag := magazine_size
var _is_reloading := false
var _knockback_enabled := false


func _ready() -> void:
	muzzle_flash.visible = false


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
	elif _current_mag <= 0:
		_start_reload()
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
	var origin := camera_transform.origin
	var basis := camera_transform.basis
	for i in range(pellet_count):
		var yaw := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
		var pitch := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
		var direction := (-basis.z).rotated(basis.y, yaw).rotated(basis.x, pitch).normalized()
		_fire_hitscan(origin, direction)


func _fire_hitscan(origin: Vector3, direction: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + direction * pellet_range
	var state := get_world_3d().direct_space_state
	var result := state.intersect_ray(query)
	if result and result.has("collider"):
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			var hit_position: Vector3 = result.position
			var distance: float = origin.distance_to(hit_position)
			var t: float = clamp(distance / pellet_range, 0.0, 1.0)
			var damage_multiplier: float = lerp(close_damage_multiplier, far_damage_multiplier, t)
			var applied_damage: float = pellet_damage * damage_multiplier
			collider.apply_damage(applied_damage)
		if _knockback_enabled and collider is CharacterBody3D:
			collider.velocity += direction * knockback_force


func _start_reload() -> void:
	if _is_reloading or magazine_size <= 0:
		return
	_is_reloading = true
	_reload_timer = reload_time
	_notify_reload_indicator(reload_time)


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
