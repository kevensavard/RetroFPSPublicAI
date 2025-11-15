extends Control

@export var line_length := 10.0
@export var gap := 4.0
@export var thickness := 2.0
@export var crosshair_color := Color(1, 1, 1, 0.85)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.LayoutPreset.PRESET_FULL_RECT)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var dir := [
		Vector2(1, 0),
		Vector2(-1, 0),
		Vector2(0, 1),
		Vector2(0, -1)
	]
	for d in dir:
		var start: Vector2 = center + d * gap
		var end: Vector2 = center + d * (gap + line_length)
		draw_line(start, end, crosshair_color, thickness, true)
	draw_circle(center, thickness * 0.5, crosshair_color)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

