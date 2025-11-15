extends Node

signal shards_changed(amount: int)
signal upgrade_purchased(id: String, level: int)

const CONFIG_PATH := "user://meta_progression.cfg"

var shards := 0
var upgrades: Dictionary = {
	"vital_core": 0,
	"lucky_array": 0,
	"siphon_matrix": 0
}

const UPGRADE_DEFS: Dictionary = {
	"vital_core": {
		"label": "Vital Core",
		"description": "+10 max HP per level.",
		"base_cost": 15,
		"cost_step": 5,
		"max_level": 10
	},
	"lucky_array": {
		"label": "Lucky Array",
		"description": "+2 Luck per level.",
		"base_cost": 12,
		"cost_step": 6,
		"max_level": 10
	},
	"siphon_matrix": {
		"label": "Siphon Matrix",
		"description": "+0.5 shard magnet range per level.",
		"base_cost": 10,
		"cost_step": 4,
		"max_level": 10
	}
}


func _ready() -> void:
	load_data()


func add_shards(amount: int) -> void:
	if amount <= 0:
		return
	shards += amount
	save_data()
	shards_changed.emit(shards)


func get_shards() -> int:
	return shards


func get_upgrade_level(id: String) -> int:
	return upgrades.get(id, 0)


func get_upgrade_cost(id: String) -> int:
	var def: Dictionary = UPGRADE_DEFS.get(id, {})
	if not def:
		return 0
	var level := get_upgrade_level(id)
	if def.max_level > 0 and level >= def.max_level:
		return -1
	return def.base_cost + def.cost_step * level


func purchase_upgrade(id: String) -> bool:
	var def: Dictionary = UPGRADE_DEFS.get(id, {})
	if not def:
		return false
	var level := get_upgrade_level(id)
	if def.max_level > 0 and level >= def.max_level:
		return false
	var cost := get_upgrade_cost(id)
	if cost < 0 or shards < cost:
		return false
	shards -= cost
	upgrades[id] = level + 1
	save_data()
	shards_changed.emit(shards)
	upgrade_purchased.emit(id, upgrades[id])
	return true


func get_bonus_health() -> float:
	return get_upgrade_level("vital_core") * 10.0


func get_bonus_luck() -> int:
	return get_upgrade_level("lucky_array") * 2


func get_bonus_pull_range() -> float:
	return get_upgrade_level("siphon_matrix") * 0.5


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		shards = cfg.get_value("meta", "shards", shards)
		for id in upgrades.keys():
			upgrades[id] = cfg.get_value("upgrades", id, upgrades[id])


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "shards", shards)
	for id in upgrades.keys():
		cfg.set_value("upgrades", id, upgrades[id])
	cfg.save(CONFIG_PATH)

