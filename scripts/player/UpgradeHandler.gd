extends Node

var player: CharacterBody3D
var bonus_jumps := 0
var has_shockwave := false
var collected_upgrades: Array = []


func _ready() -> void:
	player = get_parent() as CharacterBody3D


func add_jump() -> void:
	if player and player.has_method("add_jump_bonus"):
		player.add_jump_bonus(1)
	bonus_jumps += 1


func add_speed(multiplier: float = 1.1) -> void:
	if player:
		player.apply_speed_multiplier(multiplier)


func improve_slide(multiplier: float = 1.2) -> void:
	if player:
		player.apply_slide_multiplier(multiplier)


func improve_fire_rate(multiplier: float = 0.85) -> void:
	if player and player.has_method("improve_fire_rate"):
		player.improve_fire_rate(multiplier)


func add_max_health(amount: int) -> void:
	if not player:
		return
	if player.has_method("add_max_health"):
		player.add_max_health(amount)


func add_doublejump_shockwave() -> void:
	has_shockwave = true


func improve_wallrun_duration(multiplier: float = 1.4) -> void:
	if player:
		player.wall_run_duration *= multiplier


func add_health_regen(amount: float) -> void:
	if player and player.has_method("add_health_regen"):
		player.add_health_regen(amount)


func boost_acceleration(multiplier: float = 1.15) -> void:
	if player and player.has_method("increase_acceleration"):
		player.increase_acceleration(multiplier)


func improve_air_control(multiplier: float = 1.15) -> void:
	if player and player.has_method("increase_air_control"):
		player.increase_air_control(multiplier)


func increase_xp_pull(amount: float = 2.0) -> void:
	if player and player.has_method("add_xp_pull_range"):
		player.add_xp_pull_range(amount)


func register_upgrade(upgrade: Dictionary) -> void:
	collected_upgrades.append({
		"id": upgrade.get("id", ""),
		"label": upgrade.get("label", "Upgrade"),
		"description": upgrade.get("description", ""),
		"rarity": upgrade.get("rarity", "common")
	})


func get_applied_upgrades() -> Array:
	return collected_upgrades.duplicate()


func on_double_jump() -> void:
	if not has_shockwave or not player:
		return
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.global_transform.origin.distance_to(player.global_transform.origin) <= 5.0:
			if enemy.has_method("apply_damage"):
				enemy.apply_damage(25)


func shotgun_add_pellet(amount: int = 1) -> void:
	_call_weapon_method("shotgun", "add_pellet", [amount])


func shotgun_tighten_spread(multiplier: float = 0.85) -> void:
	_call_weapon_method("shotgun", "tighten_spread", [multiplier])


func shotgun_reduce_reload(multiplier: float = 0.8) -> void:
	_call_weapon_method("shotgun", "reduce_reload", [multiplier])


func shotgun_increase_damage(amount: float = 3.0) -> void:
	_call_weapon_method("shotgun", "increase_damage", [amount])


func shotgun_increase_magazine(amount: int = 2) -> void:
	_call_weapon_method("shotgun", "increase_magazine", [amount])


func shotgun_enable_knockback(force: float = 8.0) -> void:
	_call_weapon_method("shotgun", "enable_knockback", [force])


func shotgun_boost_close(amount: float = 0.2) -> void:
	_call_weapon_method("shotgun", "boost_close_damage", [amount])


func smg_increase_fire_rate(multiplier: float = 0.85) -> void:
	_call_weapon_method("smg", "apply_fire_rate_multiplier", [multiplier])


func smg_improve_stability(multiplier: float = 0.85) -> void:
	_call_weapon_method("smg", "improve_stability", [multiplier])


func smg_increase_magazine(amount: int = 6) -> void:
	_call_weapon_method("smg", "increase_magazine", [amount])


func smg_reduce_reload(multiplier: float = 0.85) -> void:
	_call_weapon_method("smg", "reduce_reload_time", [multiplier])


func smg_increase_damage(amount: float = 2.0) -> void:
	_call_weapon_method("smg", "increase_damage", [amount])


func pistol_increase_damage(multiplier: float = 1.1) -> void:
	_call_weapon_method("pistol", "increase_damage", [multiplier])


func railgun_faster_charge(multiplier: float = 0.85) -> void:
	pass


func railgun_increase_pierce(amount: int = 1) -> void:
	pass


func railgun_increase_damage(amount: float = 20.0) -> void:
	pass


func railgun_enable_shockwave() -> void:
	pass


func _call_weapon_method(weapon_name: String, method_name: String, args: Array = []) -> void:
	if not player or not player.has_method("get_weapon_node"):
		return
	var weapon_node: Node = player.get_weapon_node(weapon_name)
	if weapon_node and weapon_node.has_method(method_name):
		weapon_node.callv(method_name, args)

