extends Node3D

@export var fire_cooldown := 0.08
@export var damage := 9.0
@export var spread_degrees := 3.5
@export var range := 70.0
@export var magazine_size := 32
@export var reload_time := 1.3

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash
@onready var shot_audio: AudioStreamPlayer3D = $ShotAudio

var _cooldown_timer := 0.0
var _is_reloading := false
var _reload_timer := 0.0
var _current_mag := magazine_size
var _flash_timer := 0.0


func _ready() -> void:
	muzzle_flash.visible = false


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


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0 or _is_reloading:
		return
	if _current_mag <= 0:
		_start_reload()
		return
	_cooldown_timer = fire_cooldown
	_current_mag -= 1
	_fire_bullet(camera_transform)
	if _current_mag <= 0:
		_start_reload()


func _fire_bullet(camera_transform: Transform3D) -> void:
	muzzle_flash.visible = true
	_flash_timer = 0.05
	_play_shot_audio()
	var direction := -camera_transform.basis.z
	var yaw := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
	var pitch := deg_to_rad(randf_range(-spread_degrees, spread_degrees))
	var adjusted := direction.rotated(camera_transform.basis.y, yaw).rotated(camera_transform.basis.x, pitch).normalized()
	var origin := camera_transform.origin
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + adjusted * range
	var state := get_world_3d().direct_space_state
	var result := state.intersect_ray(query)
	if result and result.has("collider"):
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			collider.apply_damage(damage)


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
	fire_cooldown = max(0.03, fire_cooldown * multiplier)


func reduce_reload_time(multiplier: float) -> void:
	reload_time = max(0.25, reload_time * multiplier)


func improve_stability(multiplier: float = 0.85) -> void:
	spread_degrees = max(0.5, spread_degrees * multiplier)


func increase_magazine(amount: int = 5) -> void:
	magazine_size = max(1, magazine_size + amount)
	_current_mag = min(magazine_size, _current_mag + amount)


func increase_damage(amount: float = 1.5) -> void:
	damage += amount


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
