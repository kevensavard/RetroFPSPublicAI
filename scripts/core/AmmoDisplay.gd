extends Control

@onready var label: Label = $Label
@onready var status: Label = $Status


func set_ammo(current: int, maximum: int, reloading: bool) -> void:
	if maximum <= 0:
		label.text = "∞"
	else:
		label.text = "%d / %d" % [max(current, 0), maximum]
	if reloading:
		status.text = "RELOADING..."
		status.visible = true
	else:
		status.visible = false

