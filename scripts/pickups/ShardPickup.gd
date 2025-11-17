extends Area3D

@export var shard_amount := 1
@export var spin_speed := 2.5
@export var bob_amplitude := 0.15
@export var bob_frequency := 2.0
@export var magnet_distance := 3.0
@export var magnet_speed := 10.0

var base_position := Vector3.ZERO
var bob_time := 0.0
var player: Node3D = null

func _ready() -> void:
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	body_entered.connect(_on_body_entered)
	base_position = global_transform.origin
	_find_player()
	print("[ShardPickup] Created at ", global_transform.origin)


func _physics_process(delta: float) -> void:
	# Find player if we don't have one
	if not player or not is_instance_valid(player):
		_find_player()
	
	# Bob and spin animation (update time first)
	bob_time += delta
	
	# Magnet effect - pull toward player (use base_position for distance check)
	if player and is_instance_valid(player):
		var target := player.global_transform.origin
		var direction := target - base_position
		var distance := direction.length()
		
		if distance > 0.1 and distance <= magnet_distance:
			# Move toward player
			var step := direction.normalized() * magnet_speed * delta
			if step.length() >= distance:
				base_position = target
			else:
				base_position += step
		# If too far, base_position stays where it is (no movement)
	
	# Apply bob and spin to transform
	var bob_offset := Vector3(0, sin(bob_time * bob_frequency) * bob_amplitude, 0)
	var new_transform := global_transform
	new_transform.origin = base_position + bob_offset
	new_transform.basis = Basis(Vector3.UP, bob_time * spin_speed)
	global_transform = new_transform


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]


func _on_body_entered(body: Node) -> void:
	print("[ShardPickup] body_entered called with: ", body.name if body else "null", " is_in_group(player)=", body.is_in_group("player") if body else "false")
	if body.is_in_group("player"):
		var meta := get_node_or_null("/root/MetaProgression")
		if meta:
			meta.add_shards(shard_amount)
			print("[ShardPickup] Collected shard! Total shards: ", meta.get_shards())
		queue_free()
