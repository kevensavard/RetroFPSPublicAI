extends Node

signal shards_changed(amount: int)
signal upgrade_purchased(id: String, level: int)

const CONFIG_PATH := "user://meta_progression.cfg"

var shards := 0
var upgrades: Dictionary = {
	# Movement
	"dash_mastery": 0,
	"slide_boost": 0,
	"double_jump_plus": 0,
	"wallrun_stability": 0,
	"stamina_core": 0,
	# Combat
	"permanent_crit_bonus": 0,
	"base_damage_up": 0,
	"reload_specialist": 0,
	"ammo_efficiency": 0,
	"starter_weapon_upgrade": 0,
	# Survivability
	"health_up_1": 0,
	"health_up_2": 0,
	"health_up_3": 0,
	"health_up_4": 0,
	"damage_resist": 0,
	"death_shield": 0,
	"healing_boost": 0,
	"overhealth_cap": 0,
	# Economy/Roguelite
	"shard_booster": 0,
	"xp_gain_up": 0,
	"upgrade_luck_bonus": 0,
	"better_drops": 0,
	"guaranteed_uncommon_start": 0,
	# Weapon-specific
	"pistol_mastery": 0,
	"shotgun_mastery": 0,
	"smg_mastery": 0,
	"weapon_slot_plus": 0,
	"ammo_reserve": 0,
	# Chaos/Fun
	"wave_time_reduction": 0,
	"enemy_density_plus": 0,
	"elite_frequency": 0,
	"overdrive_start": 0
}

const UPGRADE_DEFS: Dictionary = {
	# Legacy (keep for compatibility)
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
	},
	# Movement
	"dash_mastery": {
		"label": "Dash Mastery",
		"description": "+1 dash charge permanently",
		"base_cost": 25,
		"cost_step": 10,
		"max_level": 3
	},
	"slide_boost": {
		"label": "Slide Boost",
		"description": "Slide speed +10%",
		"base_cost": 20,
		"cost_step": 8,
		"max_level": 5
	},
	"double_jump_plus": {
		"label": "Double Jump+",
		"description": "Double jump height +20%",
		"base_cost": 18,
		"cost_step": 7,
		"max_level": 5
	},
	"wallrun_stability": {
		"label": "Wallrun Stability",
		"description": "Wallrun lasts longer",
		"base_cost": 22,
		"cost_step": 9,
		"max_level": 5
	},
	"stamina_core": {
		"label": "Stamina Core",
		"description": "Stamina regenerates +20% faster",
		"base_cost": 24,
		"cost_step": 10,
		"max_level": 5
	},
	# Combat
	"permanent_crit_bonus": {
		"label": "Permanent Crit Bonus",
		"description": "+5% crit chance always",
		"base_cost": 30,
		"cost_step": 15,
		"max_level": 5
	},
	"base_damage_up": {
		"label": "Base Damage Up",
		"description": "+5% to all weapons",
		"base_cost": 35,
		"cost_step": 18,
		"max_level": 5
	},
	"reload_specialist": {
		"label": "Reload Specialist",
		"description": "-10% reload time permanently",
		"base_cost": 25,
		"cost_step": 12,
		"max_level": 5
	},
	"ammo_efficiency": {
		"label": "Ammo Efficiency",
		"description": "+15% magazine size for every weapon",
		"base_cost": 28,
		"cost_step": 14,
		"max_level": 5
	},
	"starter_weapon_upgrade": {
		"label": "Starter Weapon Upgrade",
		"description": "Pistol starts with 1 free mod",
		"base_cost": 40,
		"cost_step": 0,
		"max_level": 1
	},
	# Survivability
	"health_up_1": {
		"label": "Health Up I",
		"description": "+5 max HP",
		"base_cost": 15,
		"cost_step": 5,
		"max_level": 10
	},
	"health_up_2": {
		"label": "Health Up II",
		"description": "+10 max HP",
		"base_cost": 30,
		"cost_step": 10,
		"max_level": 10
	},
	"health_up_3": {
		"label": "Health Up III",
		"description": "+15 max HP",
		"base_cost": 45,
		"cost_step": 15,
		"max_level": 10
	},
	"health_up_4": {
		"label": "Health Up IV",
		"description": "+20 max HP",
		"base_cost": 60,
		"cost_step": 20,
		"max_level": 10
	},
	"damage_resist": {
		"label": "Damage Resist",
		"description": "-5% dmg taken",
		"base_cost": 40,
		"cost_step": 20,
		"max_level": 5
	},
	"death_shield": {
		"label": "Death Shield",
		"description": "First lethal hit survives with 1 HP (once per run)",
		"base_cost": 50,
		"cost_step": 0,
		"max_level": 1
	},
	"healing_boost": {
		"label": "Healing Boost",
		"description": "Healing orbs restore +20% more",
		"base_cost": 25,
		"cost_step": 12,
		"max_level": 5
	},
	"overhealth_cap": {
		"label": "Overhealth Cap",
		"description": "Can overheal past max HP by 25%",
		"base_cost": 35,
		"cost_step": 0,
		"max_level": 1
	},
	# Economy/Roguelite
	"shard_booster": {
		"label": "Shard Booster",
		"description": "+20% shards earned per run",
		"base_cost": 30,
		"cost_step": 15,
		"max_level": 5
	},
	"xp_gain_up": {
		"label": "XP Gain Up",
		"description": "+10% XP gain permanently",
		"base_cost": 25,
		"cost_step": 12,
		"max_level": 5
	},
	"upgrade_luck_bonus": {
		"label": "Upgrade Luck Bonus",
		"description": "+5% base upgrade rarity chance",
		"base_cost": 35,
		"cost_step": 18,
		"max_level": 5
	},
	"better_drops": {
		"label": "Better Drops",
		"description": "Enemies drop powerups more often",
		"base_cost": 28,
		"cost_step": 14,
		"max_level": 5
	},
	"guaranteed_uncommon_start": {
		"label": "Guaranteed Uncommon Start",
		"description": "First upgrade of each run is always uncommon",
		"base_cost": 45,
		"cost_step": 0,
		"max_level": 1
	},
	# Weapon-specific
	"pistol_mastery": {
		"label": "Pistol Mastery",
		"description": "+10% pistol dmg permanently",
		"base_cost": 30,
		"cost_step": 15,
		"max_level": 5
	},
	"shotgun_mastery": {
		"label": "Shotgun Mastery",
		"description": "+1 pellet permanently",
		"base_cost": 35,
		"cost_step": 18,
		"max_level": 5
	},
	"smg_mastery": {
		"label": "SMG Mastery",
		"description": "-10% SMG recoil permanently",
		"base_cost": 30,
		"cost_step": 15,
		"max_level": 5
	},
	"weapon_slot_plus": {
		"label": "Weapon Slot+",
		"description": "Unlock ability to hold two weapons instead of one (rare meta unlock!)",
		"base_cost": 100,
		"cost_step": 0,
		"max_level": 1
	},
	"ammo_reserve": {
		"label": "Ammo Reserve",
		"description": "+15% total ammo pool",
		"base_cost": 25,
		"cost_step": 12,
		"max_level": 5
	},
	# Chaos/Fun
	"wave_time_reduction": {
		"label": "Wave Time Reduction",
		"description": "Waves spawn faster permanently (more chaos)",
		"base_cost": 20,
		"cost_step": 10,
		"max_level": 5
	},
	"enemy_density_plus": {
		"label": "Enemy Density+",
		"description": "+10% more enemies but +10% more score",
		"base_cost": 25,
		"cost_step": 12,
		"max_level": 5
	},
	"elite_frequency": {
		"label": "Elite Frequency",
		"description": "More elites spawn (more rewards)",
		"base_cost": 30,
		"cost_step": 15,
		"max_level": 5
	},
	"overdrive_start": {
		"label": "Overdrive Start",
		"description": "Start each run with 5 sec of overdrive",
		"base_cost": 40,
		"cost_step": 0,
		"max_level": 1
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
	var total := 0.0
	total += get_upgrade_level("vital_core") * 10.0
	total += get_upgrade_level("health_up_1") * 5.0
	total += get_upgrade_level("health_up_2") * 10.0
	total += get_upgrade_level("health_up_3") * 15.0
	total += get_upgrade_level("health_up_4") * 20.0
	return total


func get_bonus_luck() -> int:
	var total := 0
	total += get_upgrade_level("lucky_array") * 2
	total += get_upgrade_level("upgrade_luck_bonus") * 5  # Percentage increase, not flat luck
	return total


func get_bonus_pull_range() -> float:
	return get_upgrade_level("siphon_matrix") * 0.5


func get_bonus_crit_chance() -> float:
	return get_upgrade_level("permanent_crit_bonus") * 0.05


func get_bonus_damage_multiplier() -> float:
	return 1.0 + (get_upgrade_level("base_damage_up") * 0.05)


func get_bonus_reload_speed_multiplier() -> float:
	return 1.0 - (get_upgrade_level("reload_specialist") * 0.10)


func get_bonus_magazine_size_multiplier() -> float:
	return 1.0 + (get_upgrade_level("ammo_efficiency") * 0.15)


func get_bonus_damage_resistance() -> float:
	return get_upgrade_level("damage_resist") * 0.05


func has_death_shield() -> bool:
	return get_upgrade_level("death_shield") > 0


func get_bonus_slide_speed_multiplier() -> float:
	return 1.0 + (get_upgrade_level("slide_boost") * 0.10)


func get_bonus_double_jump_height() -> float:
	return 1.0 + (get_upgrade_level("double_jump_plus") * 0.20)


func get_bonus_wallrun_duration_multiplier() -> float:
	return 1.0 + (get_upgrade_level("wallrun_stability") * 0.25)


func get_bonus_shard_multiplier() -> float:
	return 1.0 + (get_upgrade_level("shard_booster") * 0.20)


func get_bonus_xp_multiplier() -> float:
	return 1.0 + (get_upgrade_level("xp_gain_up") * 0.10)


func get_bonus_pistol_damage_multiplier() -> float:
	return 1.0 + (get_upgrade_level("pistol_mastery") * 0.10)


func get_bonus_shotgun_pellets() -> int:
	return get_upgrade_level("shotgun_mastery")


func get_bonus_smg_recoil_reduction() -> float:
	return get_upgrade_level("smg_mastery") * 0.10


func get_bonus_ammo_multiplier() -> float:
	return 1.0 + (get_upgrade_level("ammo_reserve") * 0.15)


func has_starter_weapon_upgrade() -> bool:
	return get_upgrade_level("starter_weapon_upgrade") > 0


func has_guaranteed_uncommon_start() -> bool:
	return get_upgrade_level("guaranteed_uncommon_start") > 0


func get_wave_time_reduction() -> float:
	return get_upgrade_level("wave_time_reduction") * 0.10


func get_enemy_density_multiplier() -> float:
	return 1.0 + (get_upgrade_level("enemy_density_plus") * 0.10)


func get_elite_frequency_multiplier() -> float:
	return 1.0 + (get_upgrade_level("elite_frequency") * 0.25)


func has_overdrive_start() -> bool:
	return get_upgrade_level("overdrive_start") > 0


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		shards = cfg.get_value("meta", "shards", shards)
		# Load all upgrades from UPGRADE_DEFS, not just the ones in the initial upgrades dict
		# This ensures all defined upgrades are loaded, even if they weren't in the initial dict
		for id in UPGRADE_DEFS.keys():
			var saved_level: int = cfg.get_value("upgrades", id, 0)
			upgrades[id] = saved_level  # This will add the key if it doesn't exist


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "shards", shards)
	# Save all upgrades that exist in either upgrades dict or UPGRADE_DEFS
	# This ensures all purchased upgrades are saved, even if they weren't in the initial dict
	var all_upgrade_ids: Dictionary = {}
	for id in upgrades.keys():
		all_upgrade_ids[id] = true
	for id in UPGRADE_DEFS.keys():
		all_upgrade_ids[id] = true
	
	for id in all_upgrade_ids.keys():
		var level: int = upgrades.get(id, 0)
		if level > 0:  # Only save upgrades that have been purchased
			cfg.set_value("upgrades", id, level)
	cfg.save(CONFIG_PATH)

