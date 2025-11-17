extends Node

var player: CharacterBody3D
var bonus_jumps := 0
var has_shockwave := false
var collected_upgrades: Array[Dictionary] = []
var upgrade_counts: Dictionary = {}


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


func unlock_boomerang_passive() -> void:
	if player and player.has_method("unlock_boomerang_passive"):
		player.unlock_boomerang_passive()


func unlock_pulse_nova() -> void:
	if player and player.has_method("unlock_pulse_nova"):
		player.unlock_pulse_nova()


func unlock_dash() -> void:
	if player and player.has_method("enable_dash"):
		if player.dash_enabled:
			# Already has dash - reduce cooldown
			if player.has_method("reduce_dash_cooldown"):
				player.reduce_dash_cooldown(1.0)
		else:
			# First time - enable dash
			player.enable_dash()


func register_upgrade(upgrade: Dictionary) -> void:
	collected_upgrades.append({
		"id": upgrade.get("id", ""),
		"label": upgrade.get("label", "Upgrade"),
		"description": upgrade.get("description", ""),
		"rarity": upgrade.get("rarity", "common")
	})
	var id: String = String(upgrade.get("id", ""))
	if id != "":
		upgrade_counts[id] = upgrade_counts.get(id, 0) + 1


func get_upgrade_count(id: String) -> int:
	return int(upgrade_counts.get(id, 0))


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

# Pistol mods
func pistol_increase_fire_rate(multiplier: float = 0.85) -> void:
	_call_weapon_method("pistol", "apply_fire_rate_multiplier", [multiplier])

func pistol_improve_accuracy(multiplier: float = 0.9) -> void:
	_call_weapon_method("pistol", "improve_accuracy", [multiplier])

func pistol_reduce_recoil(multiplier: float = 0.9) -> void:
	_call_weapon_method("pistol", "reduce_recoil", [multiplier])

func pistol_reduce_camera_kick(multiplier: float = 0.9) -> void:
	_call_weapon_method("pistol", "reduce_camera_kick", [multiplier])

func pistol_reduce_reload(multiplier: float = 0.85) -> void:
	_call_weapon_method("pistol", "reduce_reload_time", [multiplier])

func pistol_enable_double_tap() -> void:
	_call_weapon_method("pistol", "enable_double_tap", [])

func pistol_enable_pierce(count: int = 1) -> void:
	_call_weapon_method("pistol", "enable_pierce", [count])

func pistol_add_crit_chance(amount: float = 0.1) -> void:
	_call_weapon_method("pistol", "add_crit_chance", [amount])

func pistol_enable_emergency_reload(cooldown: float = 10.0) -> void:
	_call_weapon_method("pistol", "enable_emergency_reload", [cooldown])

func pistol_enable_ricochet(count: int = 1) -> void:
	_call_weapon_method("pistol", "enable_ricochet", [count])

func pistol_enable_marked_target(multiplier: float = 0.15) -> void:
	_call_weapon_method("pistol", "enable_marked_target", [multiplier])

func pistol_enable_deadeye(hold_time: float = 0.3) -> void:
	_call_weapon_method("pistol", "enable_deadeye", [hold_time])

func pistol_enable_slow(amount: float = 0.2) -> void:
	_call_weapon_method("pistol", "enable_slow", [amount])

func pistol_boost_crit_damage(amount: float = 1.0) -> void:
	_call_weapon_method("pistol", "boost_crit_damage", [amount])

# Shotgun mods
func shotgun_increase_spread(multiplier: float = 1.2) -> void:
	_call_weapon_method("shotgun", "increase_spread", [multiplier])

func shotgun_reduce_recoil(multiplier: float = 0.85) -> void:
	_call_weapon_method("shotgun", "reduce_recoil", [multiplier])

func shotgun_sawed_off_mod(damage_boost: float = 0.35) -> void:
	_call_weapon_method("shotgun", "sawed_off_mod", [damage_boost])

func shotgun_enable_slug_mode() -> void:
	_call_weapon_method("shotgun", "enable_slug_mode", [])

func shotgun_enable_cluster() -> void:
	_call_weapon_method("shotgun", "enable_cluster", [])

func shotgun_enable_bleed() -> void:
	_call_weapon_method("shotgun", "enable_bleed", [])

func shotgun_enable_double_burst() -> void:
	_call_weapon_method("shotgun", "enable_double_burst", [])

func shotgun_enable_shockwave() -> void:
	_call_weapon_method("shotgun", "enable_shockwave", [])

func shotgun_enable_pierce(count: int = 1) -> void:
	_call_weapon_method("shotgun", "enable_pierce", [count])

func shotgun_enable_fire() -> void:
	_call_weapon_method("shotgun", "enable_fire", [])

func shotgun_enable_vampire() -> void:
	_call_weapon_method("shotgun", "enable_vampire", [])

# SMG mods
func smg_reduce_bloom(multiplier: float = 0.8) -> void:
	_call_weapon_method("smg", "reduce_bloom", [multiplier])

func smg_faster_swap(multiplier: float = 0.9) -> void:
	_call_weapon_method("smg", "faster_swap", [multiplier])

func smg_improve_accuracy(multiplier: float = 0.95) -> void:
	_call_weapon_method("smg", "improve_accuracy", [multiplier])

func smg_enable_hyper_spray(multiplier: float = 0.75) -> void:
	_call_weapon_method("smg", "enable_hyper_spray", [multiplier])

func smg_enable_stabilizer() -> void:
	_call_weapon_method("smg", "enable_stabilizer", [])

func smg_enable_shredder(amount: float = 0.05) -> void:
	_call_weapon_method("smg", "enable_shredder", [amount])

func smg_enable_reload_dash() -> void:
	_call_weapon_method("smg", "enable_reload_dash", [])

func smg_enable_homing(interval: int = 15) -> void:
	_call_weapon_method("smg", "enable_homing", [interval])

func smg_enable_bulletstorm(duration: float = 2.0) -> void:
	_call_weapon_method("smg", "enable_bulletstorm", [duration])

func smg_enable_chain() -> void:
	_call_weapon_method("smg", "enable_chain", [])

func smg_enable_poison() -> void:
	_call_weapon_method("smg", "enable_poison", [])

func smg_enable_ghost_mag(count: int = 10) -> void:
	_call_weapon_method("smg", "enable_ghost_mag", [count])

func smg_enable_overdrive_crit() -> void:
	_call_weapon_method("smg", "enable_overdrive_crit", [])

# Generic weapon mods
func generic_improve_accuracy(multiplier: float = 0.9) -> void:
	_call_current_weapon_method("improve_accuracy", [multiplier])

func generic_faster_swap(multiplier: float = 0.9) -> void:
	# Global - handled at player level
	pass  # TODO: Implement weapon swap speed

func generic_reduce_reload(multiplier: float = 0.9) -> void:
	_call_current_weapon_method("reduce_reload_time", [multiplier])

func generic_add_crit_chance(amount: float = 0.1) -> void:
	_call_current_weapon_method("add_crit_chance", [amount])

func generic_enable_elemental() -> void:
	_call_current_weapon_method("enable_elemental", [])

func generic_enable_lucky_shot(chance: float = 0.05) -> void:
	_call_current_weapon_method("enable_lucky_shot", [chance])

func generic_enable_momentum() -> void:
	_call_current_weapon_method("enable_momentum", [])

func generic_enable_combo_loader() -> void:
	_call_current_weapon_method("enable_combo_loader", [])

func generic_boost_crit_damage(amount: float = 0.5) -> void:
	_call_current_weapon_method("boost_crit_damage", [amount])

func generic_enable_explosive() -> void:
	_call_current_weapon_method("enable_explosive", [])

func generic_enable_slow(amount: float = 0.25) -> void:
	_call_current_weapon_method("enable_slow", [amount])

func generic_enable_armor_break() -> void:
	_call_current_weapon_method("enable_armor_break", [])

func generic_enable_overkill() -> void:
	_call_current_weapon_method("enable_overkill", [])

func generic_enable_annihilator(multiplier: float = 0.2) -> void:
	_call_current_weapon_method("enable_annihilator", [multiplier])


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


func _call_current_weapon_method(method_name: String, args: Array = []) -> void:
	if not player:
		return
	var weapon_system := get_node_or_null("/root/WeaponSystem")
	if weapon_system and weapon_system.has_method("get_current_weapon_name"):
		var weapon_name: String = weapon_system.get_current_weapon_name()
		_call_weapon_method(weapon_name, method_name, args)

