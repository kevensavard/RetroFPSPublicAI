extends Node

var picked_upgrades: Array[String] = []


func record_upgrade(upgrade_name: String) -> void:
	picked_upgrades.append(upgrade_name)


func get_upgrades_as_string() -> String:
	return "; ".join(picked_upgrades)


func reset() -> void:
	picked_upgrades.clear()
