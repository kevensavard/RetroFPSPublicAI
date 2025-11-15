extends Area3D

@export var speed := 14.0
@export var damage := 25.0
@export var lifetime := 6.0
@export var trail_length := 0.4

var direction: Vector3 = Vector3.ZERO
var elapsed := 0.0


func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)


func launch(from_position: Vector3, target_position: Vector3) -> void:
	transform.origin = from_position
	direction = (target_position - from_position).normalized()


func _physics_process(delta: float) -> void:
	if direction == Vector3.ZERO:
		return
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
		return
	global_transform.origin += direction * speed * delta


func _on_body_entered(body: Node) -> void:
	if body.has_method("apply_damage"):
		body.apply_damage(damage)
	_spawn_hit_fx()
	queue_free()


func _spawn_hit_fx() -> void:
	var particles := GPUParticles3D.new()
	var material := ParticleProcessMaterial.new()
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 2.0
	material.initial_velocity_max = 4.0
	material.color = Color(1.0, 0.4, 0.2, 0.8)
	particles.amount = 20
	particles.one_shot = true
	particles.lifetime = 0.4
	particles.process_material = material
	particles.global_transform.origin = global_transform.origin
	get_tree().current_scene.add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)
