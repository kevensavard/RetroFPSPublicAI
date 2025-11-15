extends Node

var current_weapon: String = "pistol"
var has_selected_weapon := false

var weapon_stats := {
	"pistol": {
		"damage": 20.0,
		"spread": 0.02,
		"fire_rate": 0.18,
		"reload_time": 0.0,
		"magazine_size": 0
	},
	"shotgun": {
		"damage": 10.0,
		"spread": 0.12,
		"fire_rate": 0.9,
		"reload_time": 1.6,
		"magazine_size": 5
	},
	"smg": {
		"damage": 8.0,
		"spread": 0.05,
		"fire_rate": 0.08,
		"reload_time": 1.2,
		"magazine_size": 32
	},
	"rail": {
		"damage": 80.0,
		"spread": 0.0,
		"fire_rate": 1.5,
		"reload_time": 2.2,
		"magazine_size": 1
	}
}


func has_weapon() -> bool:
	return has_selected_weapon


func weapon_selected() -> bool:
	return has_selected_weapon


func set_weapon(weapon_name: String) -> void:
	if not weapon_stats.has(weapon_name):
		push_warning("Weapon '%s' not registered." % weapon_name)
		return
	current_weapon = weapon_name
	has_selected_weapon = weapon_name != "pistol"


func is_current_weapon(weapon_name: String) -> bool:
	return current_weapon == weapon_name


func get_stats(weapon_name: String = current_weapon) -> Dictionary:
	if weapon_stats.has(weapon_name):
		return weapon_stats[weapon_name]
	return {}

