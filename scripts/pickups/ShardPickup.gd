extends Area3D

@export var shard_amount := 1
@export var spin_speed := 2.5
@export var bob_amplitude := 0.15
@export var bob_frequency := 2.0

var base_position := Vector3.ZERO
var bob_time := 0.0

func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	base_position = global_transform.origin


func _physics_process(delta: float) -> void:
	bob_time += delta
	var new_transform := global_transform
	new_transform.origin = base_position + Vector3(0, sin(bob_time * bob_frequency) * bob_amplitude, 0)
	new_transform.basis = Basis(Vector3.UP, bob_time * spin_speed)
	global_transform = new_transform


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		var meta := get_node_or_null("/root/MetaProgression")
		if meta:
			meta.add_shards(shard_amount)
		queue_free()

