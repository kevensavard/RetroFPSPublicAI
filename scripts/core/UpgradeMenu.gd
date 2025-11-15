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
	{"id": "datajack", "label": "Datajack Surge", "rarity": "rare", "type": "level", "method": "increase_xp_gain", "value": 0.2, "description": "Gain 20% more XP from all sources."}
]

var weapon_offers := [
	{"id": "weapon_shotgun", "label": "Claim Shotgun", "rarity": "rare", "type": "weapon", "weapon": "shotgun", "description": "Swap to the Shotgun: close-range burst damage with shells and reloads."},
	{"id": "weapon_smg", "label": "Claim SMG", "rarity": "rare", "type": "weapon", "weapon": "smg", "description": "Swap to the SMG: rapid-fire spray with magazines and reloads."}
]

var upgrade_pools := {
	"pistol": [
		{"id": "pistol_fire_rate", "label": "Faster Trigger", "rarity": "common", "type": "player", "method": "improve_fire_rate", "value": 0.85, "description": "Reduces pistol fire cooldown by 15%."},
		{"id": "pistol_slide", "label": "Tighter Slide", "rarity": "uncommon", "type": "player", "method": "improve_slide", "description": "Improves slide speed and deceleration."},
		{"id": "pistol_speed", "label": "Gun Kata", "rarity": "rare", "type": "player", "method": "add_speed", "description": "Further boosts movement speed while using the pistol."},
		{"id": "pistol_overload", "label": "Pistol Overload", "rarity": "rare", "type": "weapon_upgrade", "weapon": "pistol", "method": "pistol_increase_damage", "value": 1.15, "description": "Empowers the pistol with 15% more damage."}
	],
	"shotgun": [
		{"id": "shotgun_pellet", "label": "+1 Pellet", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_add_pellet", "description": "Adds an extra pellet per shot."},
		{"id": "shotgun_spread", "label": "-15% Spread", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_tighten_spread", "value": 0.85, "description": "Narrows pellet spread for greater range."},
		{"id": "shotgun_reload", "label": "-20% Reload", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_reduce_reload", "value": 0.8, "description": "Faster pump reloads."},
		{"id": "shotgun_damage", "label": "+5 Pellet Damage", "rarity": "epic", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_increase_damage", "value": 5.0, "description": "Greatly increases pellet damage."},
		{"id": "shotgun_mag", "label": "+2 Shells", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_increase_magazine", "value": 2, "description": "Expands magazine capacity."},
		{"id": "shotgun_knockback", "label": "Knockback Blast", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_enable_knockback", "value": 9.0, "description": "Pellets knock enemies backward."},
		{"id": "shotgun_overpressure", "label": "Overpressure Shells", "rarity": "rare", "type": "weapon_upgrade", "weapon": "shotgun", "method": "shotgun_boost_close", "value": 0.25, "description": "Improves close-range damage scaling."}
	],
	"smg": [
		{"id": "smg_fire_rate", "label": "+15% Fire Rate", "rarity": "common", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_increase_fire_rate", "value": 0.85, "description": "Tighter fire cooldown for the SMG."},
		{"id": "smg_stability", "label": "+Stability", "rarity": "uncommon", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_improve_stability", "value": 0.85, "description": "Reduces recoil and spread."},
		{"id": "smg_mag", "label": "+8 Magazine", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_increase_magazine", "value": 8, "description": "Increases SMG magazine size."},
		{"id": "smg_reload", "label": "-20% Reload", "rarity": "rare", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_reduce_reload", "value": 0.8, "description": "Faster SMG reload."},
		{"id": "smg_damage", "label": "+4 Damage", "rarity": "epic", "type": "weapon_upgrade", "weapon": "smg", "method": "smg_increase_damage", "value": 4.0, "description": "Stronger bullets for the SMG."}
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
	if ensure_weapon:
		var weapon_choice := _get_weapon_offer()
		if not weapon_choice.is_empty():
			current_choices.append(weapon_choice)
			count -= 1
	if count > 0:
		current_choices += _generate_choices(count)
	_apply_button_styles()
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	option_buttons[0].grab_focus()


func hide_menu() -> void:
	hide()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _generate_choices(count: int) -> Array:
	var results: Array = []
	var used_ids := {}
	for _i in range(count):
		var rarity: String = "common"
		if level_system and level_system.has_method("roll_rarity"):
			rarity = level_system.roll_rarity()
		var pool := _get_pool_for_rarity(rarity)
		if pool.is_empty():
			pool = _get_all_available()
		if pool.is_empty():
			continue
		var attempts := 0
		var choice: Dictionary = pool.pick_random()
		while choice.get("id", "") in used_ids and attempts < 10:
			choice = pool.pick_random()
			attempts += 1
		if choice.get("id", "") in used_ids:
			continue
		used_ids[choice.get("id", "")] = true
		results.append(choice)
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
	return available


func _get_weapon_offer() -> Dictionary:
	if weapon_offers.is_empty():
		return {}
	return weapon_offers.pick_random()


func _upgrade_available(upgrade: Dictionary) -> bool:
	if upgrade.has("requires_weapon"):
		return _current_weapon_name() == upgrade["requires_weapon"]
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
