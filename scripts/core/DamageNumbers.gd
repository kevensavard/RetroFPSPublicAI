extends CanvasLayer

@export var lifetime := 0.8

var entries: Array = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group("damage_text_layer")


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	for entry in entries.duplicate():
		entry.elapsed += delta
		var t: float = clamp(entry.elapsed / lifetime, 0.0, 1.0)
		var world_pos: Vector3 = entry.origin + entry.offset * t + Vector3(0, t * 0.8, 0)
		if camera.is_position_behind(world_pos):
			entry.label.visible = false
		else:
			entry.label.visible = true
			var projected := camera.unproject_position(world_pos)
			var screen_pos: Vector2 = Vector2(projected.x, projected.y)
			var size: Vector2 = entry.label.get_minimum_size()
			entry.label.position = screen_pos - size * 0.5
			entry.label.modulate.a = 1.0 - t
		if entry.elapsed >= lifetime:
			entry.label.queue_free()
			entries.erase(entry)


func show_damage(amount: float, origin: Vector3) -> void:
	var label := Label.new()
	label.text = str(int(round(amount)))
	label.modulate = Color(1, 0.85, 0.2)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	add_child(label)
	entries.append({
		"label": label,
		"origin": origin,
		"offset": Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.0), randf_range(-0.3, 0.3)),
		"elapsed": 0.0
	})
