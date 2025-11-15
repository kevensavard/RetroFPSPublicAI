extends Node

signal level_up(level: int)
signal xp_changed(current_xp: int, xp_to_next: int, level: int)

var level := 1
var current_xp := 0
var xp_to_next := 20
var luck := 0
var xp_multiplier := 1.0


func add_xp(amount: int) -> void:
	var adjusted := amount
	if xp_multiplier != 1.0:
		adjusted = int(round(amount * xp_multiplier))
		if adjusted <= 0:
			adjusted = amount
	current_xp += adjusted
	_emit_xp_changed()
	while current_xp >= xp_to_next:
		current_xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.35))
		level_up.emit(level)
		_emit_xp_changed()


func reset() -> void:
	level = 1
	current_xp = 0
	xp_to_next = 20
	luck = 0
	xp_multiplier = 1.0
	_emit_xp_changed()


func _emit_xp_changed() -> void:
	xp_changed.emit(current_xp, xp_to_next, level)


func add_luck(amount: int) -> void:
	luck = clamp(luck + amount, 0, 100)


func increase_xp_gain(amount: float) -> void:
	xp_multiplier += amount
	xp_multiplier = max(0.1, xp_multiplier)


func get_rarity_distribution() -> Dictionary:
	const COMMON := 60.0
	const UNCOMMON := 25.0
	const RARE := 12.0
	const EPIC := 3.0
	var adjusted := {
		"common": max(5.0, COMMON - luck * 0.2),
		"uncommon": UNCOMMON + luck * 0.1,
		"rare": RARE + luck * 0.07,
		"epic": EPIC + luck * 0.03
	}
	var total := 0.0
	for value in adjusted.values():
		total += value
	if total <= 0.0:
		total = 1.0
	var normalized := {}
	for key in adjusted.keys():
		normalized[key] = adjusted[key] / total
	return normalized


func roll_rarity() -> String:
	var dist := get_rarity_distribution()
	var roll := randf()
	var cumulative := 0.0
	for rarity in ["common", "uncommon", "rare", "epic"]:
		cumulative += dist.get(rarity, 0.0)
		if roll <= cumulative:
			return rarity
	return "common"

