extends Area3D

@export var travel_distance := 30.0
@export var outward_speed := 34.0
@export var return_speed := 38.0
@export var damage := 25.0
@export var spin_speed := 12.0

var owner_ref: Node3D
var direction := Vector3.ZERO
var travelled := 0.0
var returning := false
var recently_hit: Dictionary = {}
var spin_axis := Vector3.UP


func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)


func launch(owner: Node3D, origin: Vector3, dir: Vector3) -> void:
	owner_ref = owner
	global_transform.origin = origin
	direction = dir.normalized()
	travelled = 0.0
	returning = false
	recently_hit.clear()
	spin_axis = Vector3(randf_range(-0.4, 0.4), 1.0, randf_range(-0.4, 0.4)).normalized()
	look_at(origin + direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	if not owner_ref or not is_instance_valid(owner_ref):
		queue_free()
		return

	var speed := return_speed if returning else outward_speed
	var move_vec: Vector3
	if returning:
		var target := owner_ref.global_transform.origin + Vector3(0, 1.3, 0)
		var to_owner := target - global_transform.origin
		if to_owner.length() <= 0.6:
			queue_free()
			return
		direction = to_owner.normalized()
		move_vec = direction * speed * delta
	else:
		move_vec = direction * speed * delta
		travelled += move_vec.length()
		if travelled >= travel_distance:
			returning = true
			recently_hit.clear()

	global_transform.origin += move_vec
	rotate_object_local(spin_axis, spin_speed * delta)


func _on_body_entered(body: Node) -> void:
	if not body or not is_instance_valid(body):
		return
	if body == owner_ref:
		return
	if recently_hit.has(body):
		return
	recently_hit[body] = true
	if body.has_method("apply_damage"):
		body.apply_damage(damage)


