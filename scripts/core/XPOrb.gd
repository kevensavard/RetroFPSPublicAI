extends Area3D

@export var xp_amount := 10
@export var magnet_distance := 2.0
@export var magnet_speed := 8.0
@export var pulse_scale := 0.15
@export var pulse_speed := 4.0
@export var fall_speed := 4.0
@export var minimum_height := 0.25

var player: Node3D
var pulse_time := 0.0
var grounded := false
@onready var level_system: Node = get_node("/root/LevelSystem")


func _ready() -> void:
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	body_entered.connect(_on_body_entered)
	add_to_group("xp_orbs")


func _physics_process(delta: float) -> void:
	if not player or not is_instance_valid(player):
		_find_player()
		return

	if not grounded:
		var drop_position := global_transform.origin
		drop_position.y = max(drop_position.y - fall_speed * delta, minimum_height)
		if drop_position.y <= minimum_height + 0.01:
			grounded = true
		global_transform.origin = drop_position

	var target := player.global_transform.origin
	var direction := target - global_transform.origin
	if direction.is_zero_approx():
		return
	var bonus_distance := 0.0
	if player.has_method("get_xp_pull_range"):
		bonus_distance = player.get_xp_pull_range()
	var effective_distance := magnet_distance + bonus_distance
	if effective_distance > 0.1 and direction.length() <= effective_distance:
		var step := direction.normalized() * magnet_speed * delta
		if step.length() > direction.length():
			global_transform.origin = target
		else:
			global_transform.origin += step

	pulse_time += delta * pulse_speed
	var scale_factor := 1.0 + sin(pulse_time) * pulse_scale
	scale = Vector3.ONE * scale_factor


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_collect(body)


func _collect(body: Node) -> void:
	if body.has_method("collect_xp"):
		body.collect_xp(xp_amount)
	else:
		level_system.add_xp(xp_amount)
	queue_free()


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
