extends Control

@onready var upgrade_list_label: Label = $Panel/UpgradeList

var _current_upgrades: String = ""
var _is_showing := false


func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if _is_showing:
		var mouse_pos := get_viewport().get_mouse_position()
		_update_tooltip_position(mouse_pos)


func show_tooltip(upgrades_string: String, mouse_pos: Vector2) -> void:
	if upgrades_string.is_empty() or not upgrade_list_label:
		hide()
		_is_showing = false
		return
	
	_current_upgrades = upgrades_string
	upgrade_list_label.text = upgrades_string
	_is_showing = true
	show()
	_update_tooltip_position(mouse_pos)


func _update_tooltip_position(mouse_pos: Vector2) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var tooltip_size := size
	var offset := Vector2(20, -tooltip_size.y / 2.0)
	
	position = mouse_pos + offset
	# Clamp to viewport
	if position.x + tooltip_size.x > viewport_size.x:
		position.x = mouse_pos.x - tooltip_size.x - offset.x
	if position.y + tooltip_size.y > viewport_size.y:
		position.y = mouse_pos.y - tooltip_size.y
	if position.y < 0:
		position.y = mouse_pos.y + offset.y + tooltip_size.y


func hide_tooltip() -> void:
	hide()
	_is_showing = false
	_current_upgrades = ""

