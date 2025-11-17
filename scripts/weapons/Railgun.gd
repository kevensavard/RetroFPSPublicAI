extends Node3D

@export var charge_time := 1.0
@export var cooldown := 1.5
@export var damage := 120.0
@export var pierce_count := 3
@export var max_range := 200.0
@export var shockwave_radius := 4.0
@export var shockwave_damage := 40.0
@export var flash_time := 0.12

@onready var muzzle_flash: MeshInstance3D = $MuzzleFlash

var _charge_timer := 0.0
var _cooldown_timer := 0.0
var _charging := false
var _shockwave_on_hit := false
var _flash_timer := 0.0
var _pending_transform: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	muzzle_flash.visible = false


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _charging:
		_charge_timer -= delta
		if _charge_timer <= 0.0:
			_charging = false
			_fire_railgun()
	if muzzle_flash.visible:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false


func trigger_fire(camera_transform: Transform3D) -> void:
	if _cooldown_timer > 0.0 or _charging:
		return
	_charging = true
	_charge_timer = charge_time
	_pending_transform = camera_transform


func _fire_railgun() -> void:
	_cooldown_timer = cooldown
	muzzle_flash.visible = true
	_flash_timer = flash_time
	var camera_transform: Transform3D = _pending_transform if _pending_transform else global_transform
	_pending_transform = Transform3D()
	var origin := camera_transform.origin
	var direction := -camera_transform.basis.z
	var query := PhysicsRayQueryParameters3D.new()
	query.from = origin
	query.to = origin + direction * max_range
	query.hit_from_inside = true
	query.collide_with_areas = true

	var state := get_world_3d().direct_space_state
	var remaining := pierce_count
	var from_point := origin
	while remaining >= 0:
		query.from = from_point
		var result := state.intersect_ray(query)
		if not result:
			break
		var collider: Object = result.collider
		if collider and collider.has_method("apply_damage"):
			collider.apply_damage(damage)
		if _shockwave_on_hit:
			_trigger_shockwave(result.position)
		from_point = result.position + direction * 0.1
		remaining -= 1


func apply_fire_rate_multiplier(multiplier: float) -> void:
	cooldown = max(0.4, cooldown * multiplier)


func improve_charge_speed(multiplier: float) -> void:
	charge_time = max(0.2, charge_time * multiplier)


func increase_pierce(amount: int = 1) -> void:
	pierce_count = max(1, pierce_count + amount)


func increase_damage(amount: float = 20.0) -> void:
	damage += amount


func enable_shockwave() -> void:
	_shockwave_on_hit = true


func _trigger_shockwave(position: Vector3) -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.global_transform.origin.distance_to(position) <= shockwave_radius:
			if enemy.has_method("apply_damage"):
				enemy.apply_damage(shockwave_damage)


func manual_reload() -> void:
	pass


func get_ammo_state() -> Dictionary:
	var reloading := _charging or _cooldown_timer > 0.0
	var current := 0
	if not reloading:
		current = 1
	return {"current": current, "max": 1, "reloading": reloading}
