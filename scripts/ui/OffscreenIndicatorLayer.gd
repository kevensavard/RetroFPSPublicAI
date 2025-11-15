extends CanvasLayer

@export var margin := 48.0
@export var enemy_indicator_size := Vector2(28, 18)
@export var enemy_indicator_color := Color(1.0, 0.2, 0.2, 0.95)
@export var orb_indicator_size := Vector2(18, 12)
@export var orb_indicator_color := Color(1.0, 0.75, 0.2, 0.9)

const INF := 1.0e9
const ENEMY_GROUP := "enemies"
const ORB_GROUP := "xp_orbs"

var indicators: Dictionary = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		_hide_all()
		return

	var screen_rect := get_viewport().get_visible_rect()
	var screen_size: Vector2 = screen_rect.size
	var center: Vector2 = screen_size * 0.5
	var bounds: Vector2 = Vector2(max(center.x - margin, 1.0), max(center.y - margin, 1.0))

	var active: Dictionary = {}
	_process_group(ORB_GROUP, orb_indicator_color, orb_indicator_size, 0, active, camera, screen_size, center, bounds)
	_process_group(ENEMY_GROUP, enemy_indicator_color, enemy_indicator_size, 1, active, camera, screen_size, center, bounds)
	_cleanup_indicators(active)


func _process_group(group: String, color: Color, size: Vector2, priority: int, active: Dictionary, camera: Camera3D, screen_size: Vector2, center: Vector2, bounds: Vector2) -> void:
	for entity in get_tree().get_nodes_in_group(group):
		if not is_instance_valid(entity):
			continue
		var world_pos: Vector3 = entity.global_transform.origin
		var projected := camera.unproject_position(world_pos)
		var screen_pos := Vector2(projected.x, projected.y)
		var is_visible := not camera.is_position_behind(world_pos) and _point_in_screen(screen_pos, screen_size)
		if is_visible:
			_hide_indicator(entity)
			continue
		var direction: Vector2 = screen_pos - center
		if direction.length() < 0.001:
			direction = Vector2(0, -1)
		if camera.is_position_behind(world_pos):
			direction = -direction
		direction = direction.normalized()
		var t_x: float = bounds.x / abs(direction.x) if abs(direction.x) > 0.0001 else INF
		var t_y: float = bounds.y / abs(direction.y) if abs(direction.y) > 0.0001 else INF
		var distance: float = min(t_x, t_y)
		if distance == INF:
			distance = 0.0
		var edge_pos: Vector2 = center + direction * distance

		var indicator: ColorRect = _get_indicator(entity, size, color, priority)
		indicator.position = edge_pos - size * 0.5
		indicator.rotation = atan2(direction.y, direction.x)
		indicator.visible = true
		active[entity] = true


func _point_in_screen(point: Vector2, screen_size: Vector2) -> bool:
	return point.x >= 0.0 and point.x <= screen_size.x and point.y >= 0.0 and point.y <= screen_size.y


func _get_indicator(entity: Node, size: Vector2, color: Color, priority: int) -> ColorRect:
	var indicator: ColorRect = indicators.get(entity)
	if indicator:
		indicator.size = size
		indicator.pivot_offset = size * 0.5
		indicator.color = color
		indicator.z_index = priority
		return indicator
	indicator = _create_indicator(size, color, priority)
	indicators[entity] = indicator
	return indicator


func _create_indicator(size: Vector2, color: Color, priority: int) -> ColorRect:
	var rect := ColorRect.new()
	rect.size = size
	rect.color = color
	rect.pivot_offset = size * 0.5
	rect.anchor_left = 0.0
	rect.anchor_top = 0.0
	rect.anchor_right = 0.0
	rect.anchor_bottom = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	rect.z_index = priority
	add_child(rect)
	return rect


func _hide_indicator(enemy: Node) -> void:
	var indicator: ColorRect = indicators.get(enemy)
	if indicator:
		indicator.visible = false


func _hide_all() -> void:
	for indicator in indicators.values():
		if indicator:
			indicator.visible = false


func _cleanup_indicators(active: Dictionary) -> void:
	var to_remove: Array = []
	for enemy in indicators.keys():
		var indicator: ColorRect = indicators[enemy]
		if not is_instance_valid(enemy):
			if indicator:
				indicator.queue_free()
			to_remove.append(enemy)
		elif not active.has(enemy):
			if indicator:
				indicator.visible = false
	for enemy in to_remove:
		indicators.erase(enemy)

