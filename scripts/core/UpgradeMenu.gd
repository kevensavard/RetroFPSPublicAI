extends CanvasLayer

signal upgrade_selected(upgrade_id: String)

const RARITY_COLORS := {
	"common": Color.WHITE,
	"uncommon": Color(0.4, 0.9, 0.4),
	"rare": Color(0.4, 0.6, 0.9),
	"epic": Color(0.7, 0.4, 0.9)
}

var base_upgrades := [
	{"id": "luck_plus", "label": "+1 Luck", "rarity": "uncommon", "type": "level", "method": "add_luck", "value": 1, "description": "Increases Luck by 1, improving odds for rarer upgrades."},
	{"id": "max_hp", "label": "+25 Max HP", "rarity": "common", "type": "player", "method": "add_max_health", "value": 25, "description": "Raises maximum health by 25 and heals the same amount."},
	{"id": "move_speed", "label": "+10% Move Speed", "rarity": "common", "type": "player", "method": "add_speed", "description": "Boosts base walk and sprint speed by 10%."},
	{"id": "pistol_fire_rate", "label": "+20% Pistol Fire Rate", "rarity": "common", "type": "player", "method": "improve_fire_rate", "value": 0.8, "requires_weapon": "pistol", "description": "Only for the pistol. Reduces fire cooldown by 20%."},
	{"id": "shockwave_jump", "label": "Double-Jump Shockwave", "rarity": "rare", "type": "player", "method": "add_doublejump_shockwave", "description": "Double jumps emit a close-range shockwave."},
	{"id": "vital_drip", "label": "Vital Drip", "rarity": "uncommon", "type": "player", "method": "add_health_regen", "value": 0.75, "description": "Adds slow passive health regeneration."},
	{"id": "kinetic_shielding", "label": "+35 Max HP", "rarity": "rare", "type": "player", "method": "add_max_health", "value": 35, "description": "Bulky armor plates push max HP higher."},
	{"id": "velocity_loop", "label": "+15% Move Speed", "rarity": "uncommon", "type": "player", "method": "add_speed", "value": 1.15, "description": "Overclocks sprint servos for more speed."},
	{"id": "turbo_actuators", "label": "Turbo Actuators", "rarity": "rare", "type": "player", "method": "boost_acceleration", "value": 1.2, "description": "Increases ground acceleration for faster starts."},
	{"id": "air_control_fins", "label": "Air Control Fins", "rarity": "rare", "type": "player", "method": "improve_air_control", "value": 1.25, "description": "Better in-air steering for trick jumps."},
	{"id": "wall_grip", "label": "Wall Grip Enhancers", "rarity": "rare", "type": "player", "method": "improve_wallrun_duration", "value": 1.35, "description": "Increase wall-run time before falling."},
	{"id": "lucky_coin", "label": "+5 Luck", "rarity": "common", "type": "level", "method": "add_luck", "value": 5, "description": "Small luck charm increases rare roll odds."},
	{"id": "micro_tractor", "label": "Micro Tractor Field", "rarity": "common", "type": "player", "method": "increase_xp_pull", "value": 2.5, "description": "Slightly increases XP pickup range."},
	{"id": "grav_harness", "label": "Gravity Harness", "rarity": "rare", "type": "player", "method": "increase_xp_pull", "value": 4.5, "description": "Greatly extends XP pickup range."},
	{"id": "datajack", "label": "Datajack Surge", "rarity": "rare", "type": "level", "method": "increase_xp_gain", "value": 0.2, "description": "Gain 20% more XP from all sources."},
	{"id": "boomerang_core", "label": "Boomerang Core", "rarity": "rare", "type": "player", "method": "unlock_boomerang_passive", "description": "Automatically launches a psionic boomerang every few seconds. Picking again shortens the cooldown."},
	{"id": "pulse_nova", "label": "Pulse Nova", "rarity": "uncommon", "type": "player", "method": "unlock_pulse_nova", "description": "Emits a shock pulse that damages nearby enemies periodically. Additional picks increase damage and reduce downtime."},
	{"id": "dash", "label": "Dash", "rarity": "uncommon", "type": "player", "method": "unlock_dash", "description": "Dash a short distance. You are invincible while dashing. Additional picks reduce cooldown."}
]

var weapon_offers := [
	{"id": "weapon_shotgun", "label": "Claim Shotgun", "rarity": "rare", "type": "weapon", "weapon": "shotgun", "description": "Swap to the Shotgun: close-range burst damage with shells and reloads."},
	{"id": "weapon_smg", "label": "Claim SMG", "rarity": "rare", "type": "weapon", "weapon": "smg", "description": "Swap to the SMG: rapid-fire spray with magazines and reloads."}
]

var upgrade_pools := {
	"pistol": [
		# Common
		{"id": "pistol_quickdraw", "label": "Quickdraw", "rarity": "common", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_increase_fire_rate", "value": 0.85, "description": "+15% fire rate"},
		{"id": "pistol_sharpened_focus", "label": "Sharpened Focus", "rarity": "common", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_improve_accuracy", "value": 0.9, "description": "+10% accuracy"},
		{"id": "pistol_lightweight_frame", "label": "Lightweight Frame", "rarity": "common", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_reduce_recoil", "value": 0.9, "description": "-10% recoil"},
		{"id": "pistol_recoil_dampener", "label": "Recoil Dampener", "rarity": "common", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_reduce_camera_kick", "value": 0.9, "description": "Camera kick reduced"},
		{"id": "pistol_fast_hands", "label": "Fast Hands", "rarity": "common", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_reduce_reload", "value": 0.85, "description": "Reload speed +15%"},
		# Uncommon
		{"id": "pistol_double_tap", "label": "Double Tap", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_double_tap", "description": "Fires a small ghost bullet for 30% dmg"},
		{"id": "pistol_piercing_round", "label": "Piercing Round", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_pierce", "value": 1, "description": "Bullets pierce 1 enemy"},
		{"id": "pistol_weakpoint_seeker", "label": "Weakpoint Seeker", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_add_crit_chance", "value": 0.1, "description": "+10% crit chance"},
		{"id": "pistol_tight_spread", "label": "Tight Spread", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_improve_accuracy", "value": 0.8, "description": "Accuracy improved 20%"},
		{"id": "pistol_emergency_reload", "label": "Emergency Reload", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_emergency_reload", "value": 10.0, "description": "Instant reload when mag hits 0 (10s cooldown)"},
		# Rare
		{"id": "pistol_ricochet", "label": "Ricochet Rounds", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_ricochet", "value": 1, "description": "Bullets bounce 1 time"},
		{"id": "pistol_marked_target", "label": "Marked Target", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_marked_target", "value": 0.15, "description": "Hitting an enemy increases pistol dmg to them by 15%"},
		{"id": "pistol_deadeye", "label": "Deadeye", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_deadeye", "value": 0.3, "description": "Holding still for 0.3 sec grants 30% bonus dmg"},
		{"id": "pistol_temporal_shot", "label": "Temporal Shot", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_enable_slow", "value": 0.2, "description": "Hits slow enemies by 20%"},
		{"id": "pistol_sharpshooters_fury", "label": "Sharpshooter's Fury", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_boost_crit_damage", "value": 1.0, "description": "Crits deal +100% dmg"}
	],
	"shotgun": [
		# Common
		{"id": "shotgun_bigger_shells", "label": "Bigger Shells", "rarity": "common", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_increase_damage", "value": 2.0, "description": "+10% damage"},
		{"id": "shotgun_expanded_spread", "label": "Expanded Spread", "rarity": "common", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_increase_spread", "value": 1.2, "description": "+20% wider cone"},
		{"id": "shotgun_swift_pump", "label": "Swift Pump", "rarity": "common", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_reduce_reload", "value": 0.85, "description": "+15% reload speed"},
		{"id": "shotgun_stability_grip", "label": "Stability Grip", "rarity": "common", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_reduce_recoil", "value": 0.85, "description": "-15% recoil"},
		{"id": "shotgun_extra_pellet", "label": "Extra Pellet", "rarity": "common", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_add_pellet", "value": 1, "description": "+1 pellet"},
		# Uncommon
		{"id": "shotgun_sawed_off", "label": "Sawed-Off Mod", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_sawed_off_mod", "value": 0.35, "description": "HUGE spread but +35% dmg"},
		{"id": "shotgun_slug_alt", "label": "Slug Alternate Fire", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_slug_mode", "description": "Alt mode shoots a single slug (high dmg, high recoil)"},
		{"id": "shotgun_cluster_shot", "label": "Cluster Shot", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_cluster", "description": "Pellets explode into micro-pellets on hit (small AoE)"},
		{"id": "shotgun_bleed_pellets", "label": "Bleed Pellets", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_bleed", "description": "Enemies hit take bonus DoT"},
		{"id": "shotgun_concussive_blast", "label": "Concussive Blast", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_knockback", "value": 9.0, "description": "Pellet hits apply knockback"},
		# Rare
		{"id": "shotgun_double_barrel", "label": "Double-Barrel Burst", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_double_burst", "description": "Shotgun fires 2 fast bursts"},
		{"id": "shotgun_shockwave_shells", "label": "Shockwave Shells", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_shockwave", "description": "Hits emit a radial shockwave"},
		{"id": "shotgun_piercing_buckshot", "label": "Piercing Buckshot", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_pierce", "value": 1, "description": "Pellets pierce 1 enemy"},
		{"id": "shotgun_dragons_breath", "label": "Dragon's Breath", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_fire", "description": "Pellets ignite enemies"},
		{"id": "shotgun_vampire_shells", "label": "Vampire Shells", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_vampire", "description": "Killing with shotgun restores small HP"}
	],
	"smg": [
		# Common
		{"id": "smg_extended_mag", "label": "Extended Mag", "rarity": "common", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_increase_magazine", "value": 6, "description": "+20% magazine size"},
		{"id": "smg_recoil_control", "label": "Recoil Control", "rarity": "common", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_reduce_bloom", "value": 0.8, "description": "-20% spread bloom"},
		{"id": "smg_overclocked_motor", "label": "Overclocked Motor", "rarity": "common", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_increase_fire_rate", "value": 0.88, "description": "+12% fire rate"},
		{"id": "smg_tuned_barrel", "label": "Tuned Barrel", "rarity": "common", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_improve_accuracy", "value": 0.95, "description": "Slightly improved accuracy"},
		# Uncommon
		{"id": "smg_hyper_spray", "label": "Hyper Spray", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_hyper_spray", "value": 0.75, "description": "While sprinting, fire rate +25%"},
		{"id": "smg_stabilizer_core", "label": "Stabilizer Core", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_stabilizer", "description": "Moving decreases spread instead of increasing it"},
		{"id": "smg_shredder_rounds", "label": "Shredder Rounds", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_shredder", "value": 0.05, "description": "Bullets deal 5% armor shred per hit"},
		{"id": "smg_reload_dash", "label": "Reload Dash Cancel", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_reload_dash", "requires_dash": true, "description": "Dashing cancels reload animation"},
		{"id": "smg_homing_burst", "label": "Homing Microburst", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_homing", "value": 15, "description": "Every 15 bullets, fire 1 weak homing shot"},
		# Rare
		{"id": "smg_bulletstorm", "label": "Bulletstorm", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_bulletstorm", "value": 2.0, "description": "Holding fire for 2 sec boosts fire rate massively"},
		{"id": "smg_electric_rounds", "label": "Electric Rounds", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_chain", "description": "Bullets ricochet to closest enemy. Additional picks add 1 more bounce"},
		{"id": "smg_toxic_spray", "label": "Toxic Spray", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_poison", "description": "Bullets apply poison stacking"},
		{"id": "smg_ghost_magazine", "label": "Ghost Magazine", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_ghost_mag", "value": 10, "description": "First 10 bullets cost 0 ammo"},
		{"id": "smg_overdrive_mode", "label": "Overdrive Mode", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_enable_overdrive_crit", "description": "Crit chance increases with movement speed"}
	],
	"generic": [
		# Common
		{"id": "generic_precision_grip", "label": "Precision Grip", "rarity": "common", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_improve_accuracy", "value": 0.9, "description": "+10% accuracy"},
		{"id": "generic_quick_reload", "label": "Quick Reload", "rarity": "common", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_reduce_reload", "value": 0.9, "description": "+10% reload"},
		{"id": "generic_improved_sights", "label": "Improved Sights", "rarity": "common", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_add_crit_chance", "value": 0.1, "description": "+10% crit rate"},
		# Uncommon
		{"id": "generic_elemental_rounds", "label": "Elemental Rounds", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_elemental", "description": "Random element on hit (fire, electric, toxic)"},
		{"id": "generic_lucky_shot", "label": "Lucky Shot", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_lucky_shot", "value": 0.05, "description": "+5% chance to deal x3 dmg"},
		{"id": "generic_momentum_shot", "label": "Momentum Shot", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_momentum", "description": "Damage increases while moving"},
		{"id": "generic_combo_loader", "label": "Combo Loader", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_combo_loader", "description": "Reload speed increases with kill streak"},
		{"id": "generic_vital_strike", "label": "Vital Strike", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_boost_crit_damage", "value": 0.5, "description": "+50% crit dmg"},
		# Rare
		{"id": "generic_explosive_rounds", "label": "Explosive Rounds", "rarity": "rare", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_explosive", "description": "Bullets explode in small AoE"},
		{"id": "generic_chrono_rounds", "label": "Chrono Rounds", "rarity": "rare", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_slow", "value": 0.25, "description": "Bullets slow enemies by 25%"},
		{"id": "generic_void_shells", "label": "Void Shells", "rarity": "rare", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_armor_break", "description": "Hits apply armor break (big dmg bonus)"},
		{"id": "generic_overkill", "label": "Overkill", "rarity": "rare", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_overkill", "description": "Killing blows create a splash shockwave"},
		{"id": "generic_annihilator_core", "label": "Annihilator Core", "rarity": "rare", "type": "weapon_upgrade", "weapon": "generic", "method": "generic_enable_annihilator", "value": 0.2, "description": "Shots deal +20% dmg for each nearby enemy"}
	]
}

@onready var root_control: Control = $Root
@onready var option_buttons := [
	$Root/Panel/VBoxContainer/Option1,
	$Root/Panel/VBoxContainer/Option2,
	$Root/Panel/VBoxContainer/Option3
]

@onready var level_system := get_node("/root/LevelSystem")
@onready var weapon_system := get_node("/root/WeaponSystem")

var upgrade_handler: Node
var player_ref: Node
var current_choices: Array = []
var weapon_offers_disabled := false


func _ready() -> void:
	hide()
	process_mode = PROCESS_MODE_ALWAYS
	if root_control:
		root_control.mouse_filter = Control.MOUSE_FILTER_STOP
	for button in option_buttons:
		button.pressed.connect(_on_option_pressed.bind(button))


func show_menu(handler: Node, player: Node) -> void:
	upgrade_handler = handler
	player_ref = player
	var ensure_weapon := not _weapon_selected() and not weapon_offers_disabled
	var count := option_buttons.size()
	current_choices = []
	var excluded_ids := {}
	if ensure_weapon:
		var weapon_choice := _get_weapon_offer()
		if not weapon_choice.is_empty():
			var decorated_weapon := _decorate_upgrade(weapon_choice)
			current_choices.append(decorated_weapon)
			excluded_ids[decorated_weapon.get("id", "")] = true
			count -= 1
	if count > 0:
		current_choices += _generate_choices(count, excluded_ids)
	_apply_button_styles()
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	option_buttons[0].grab_focus()


func hide_menu() -> void:
	hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _generate_choices(count: int, excluded_ids: Dictionary = {}) -> Array:
	var results: Array = []
	var used_ids := excluded_ids.duplicate()
	# Get the full available pool once and filter it
	var full_pool := _get_all_available()
	var available_pool := []
	for upgrade in full_pool:
		var upgrade_id: String = upgrade.get("id", "")
		if not upgrade_id in used_ids:
			available_pool.append(upgrade)
	
	for _i in range(count):
		if available_pool.is_empty():
			break
		var rarity: String = "common"
		if level_system and level_system.has_method("roll_rarity"):
			rarity = level_system.roll_rarity()
		# Filter available pool by rarity
		var rarity_pool := []
		for upgrade in available_pool:
			if upgrade.get("rarity", "common") == rarity:
				rarity_pool.append(upgrade)
		# If no upgrades of this rarity, use the full available pool
		if rarity_pool.is_empty():
			rarity_pool = available_pool.duplicate()
		
		# Pick a random choice from the rarity pool
		var choice: Dictionary = rarity_pool.pick_random()
		var decorated := _decorate_upgrade(choice)
		var choice_id: String = decorated.get("id", "")
		
		# Mark as used and remove from available pool
		used_ids[choice_id] = true
		# Remove the chosen upgrade from available_pool by finding and removing it
		for j in range(available_pool.size() - 1, -1, -1):
			if available_pool[j].get("id", "") == choice_id:
				available_pool.remove_at(j)
				break
		results.append(decorated)
	return results


func _get_pool_for_rarity(rarity: String) -> Array:
	var pool: Array = []
	for upgrade in _get_all_available():
		if upgrade.get("rarity", "common") == rarity:
			pool.append(upgrade)
	return pool


func _get_all_available() -> Array:
	var available: Array = []
	for upgrade in base_upgrades:
		if _upgrade_available(upgrade):
			available.append(upgrade)
	var weapon_selected := _weapon_selected()
	if not weapon_selected and not weapon_offers_disabled:
		for offer in weapon_offers:
			if _upgrade_available(offer):
				available.append(offer)
	var current_weapon := _current_weapon_name()
	if upgrade_pools.has(current_weapon):
		for upgrade in upgrade_pools[current_weapon]:
			if _upgrade_available(upgrade):
				available.append(upgrade)
	# Add generic weapon mods that can be picked by any weapon
	if upgrade_pools.has("generic"):
		for upgrade in upgrade_pools["generic"]:
			if _upgrade_available(upgrade):
				available.append(upgrade)
	return available


func _get_weapon_offer() -> Dictionary:
	if weapon_offers.is_empty():
		return {}
	return weapon_offers.pick_random()


func _upgrade_available(upgrade: Dictionary) -> bool:
	if upgrade.has("requires_weapon"):
		return _current_weapon_name() == upgrade["requires_weapon"]
	
	# Dash upgrade can appear anytime (first pick unlocks, subsequent picks reduce cooldown)
	# So we always allow it
	if upgrade.get("id", "") == "dash":
		return true
	
	# Dash-dependent upgrades should only appear if player has dash
	if upgrade.has("requires_dash"):
		if not player_ref:
			return false
		# Check if player has dash_enabled property and it's true
		var dash_prop = player_ref.get("dash_enabled")
		if dash_prop != null:
			return dash_prop == true
		return false
	
	return true


func _current_weapon_name() -> String:
	if weapon_system:
		return weapon_system.current_weapon
	return "pistol"


func _weapon_selected() -> bool:
	if not weapon_system:
		return false
	return weapon_system.has_selected_weapon


func _apply_button_styles() -> void:
	for i in range(option_buttons.size()):
		var button: Button = option_buttons[i]
		if i >= current_choices.size():
			button.visible = false
			continue
		button.visible = true
		var upgrade: Dictionary = current_choices[i]
		_set_button_content(button, upgrade, i)
		var rarity: String = upgrade.get("rarity", "common")
		var color: Color = RARITY_COLORS.get(rarity, Color.WHITE)
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("font_hover_color", color.lightened(0.2))
		button.add_theme_color_override("font_focus_color", color.lightened(0.3))


func _on_option_pressed(button: Button) -> void:
	var idx: int = option_buttons.find(button)
	if idx == -1 or idx >= current_choices.size():
		return
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
	var upgrade: Dictionary = current_choices[idx]
	_apply_upgrade(upgrade)
	
	# Track upgrade (additive only)
	var upgrade_tracker := get_node_or_null("/root/UpgradeTracker")
	if upgrade_tracker:
		var upgrade_label: String = upgrade.get("label", "")
		if upgrade_label.is_empty():
			upgrade_label = upgrade.get("id", "")
		upgrade_tracker.record_upgrade(upgrade_label)
	
	hide_menu()
	upgrade_selected.emit(upgrade.get("id", ""))


func _apply_upgrade(upgrade: Dictionary) -> void:
	var upgrade_type: String = upgrade.get("type", "player")
	match upgrade_type:
		"level":
			if level_system and upgrade.has("method"):
				level_system.callv(upgrade["method"], [upgrade.get("value", 0)])
		"player":
			if upgrade_handler and upgrade_handler.has_method(upgrade.get("method", "")):
				var value = upgrade.get("value")
				if value != null:
					upgrade_handler.call(upgrade["method"], value)
				else:
					upgrade_handler.call(upgrade["method"])
		"weapon":
			var weapon_name: String = upgrade.get("weapon", "pistol")
			if player_ref and player_ref.has_method("swap_weapon"):
				player_ref.swap_weapon(weapon_name)
			weapon_offers_disabled = true
		"weapon_upgrade":
			if upgrade_handler and upgrade_handler.has_method(upgrade.get("method", "")):
				var arg_value: Variant = upgrade.get("value")
				if arg_value != null:
					upgrade_handler.call(upgrade["method"], arg_value)
				else:
					upgrade_handler.call(upgrade["method"])

	if upgrade_handler and upgrade_handler.has_method("register_upgrade"):
		upgrade_handler.register_upgrade(upgrade)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index := _key_to_index(event.keycode)
		if index == -1:
			return
		if index >= option_buttons.size():
			return
		var button: Button = option_buttons[index]
		if not button.visible or button.disabled:
			return
		button.emit_signal("pressed")
		get_viewport().set_input_as_handled()


func _key_to_index(keycode: int) -> int:
	match keycode:
		KEY_1, KEY_KP_1:
			return 0
		KEY_2, KEY_KP_2:
			return 1
		KEY_3, KEY_KP_3:
			return 2
		_:
			return -1


func _set_button_content(button: Button, upgrade: Dictionary, index: int) -> void:
	var title: String = upgrade.get("label", "Upgrade")
	var description: String = upgrade.get("description", "")
	button.text = "%d) %s\n%s" % [index + 1, title, description]


func _decorate_upgrade(upgrade: Dictionary) -> Dictionary:
	var decorated: Dictionary = upgrade.duplicate(true)
	if not upgrade_handler or not upgrade_handler.has_method("get_upgrade_count"):
		return decorated
	var id: String = String(decorated.get("id", ""))
	var count: int = upgrade_handler.get_upgrade_count(id)
	if id == "pulse_nova" and count > 0:
		decorated["label"] = "Pulse Nova Upgrade"
		decorated["description"] = "Further lowers cooldown by 12% and boosts pulse damage (+6) and radius (+0.8m)."
	elif id == "boomerang_core" and count > 0:
		decorated["label"] = "Boomerang Core Upgrade"
		decorated["description"] = "Shortens boomerang cooldown by 15% and keeps all previous boomerang benefits."
	return decorated
