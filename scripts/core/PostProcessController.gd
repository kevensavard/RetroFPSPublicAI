extends WorldEnvironment

@export var pixel_shader: Shader = preload("res://assets/shaders/pixel_blur.gdshader")

var overlay_layer: CanvasLayer
var overlay_rect: ColorRect


func _ready() -> void:
	if not pixel_shader:
		return
	_create_overlay()
	if get_viewport():
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	if overlay_layer and overlay_layer.is_inside_tree():
		overlay_layer.queue_free()


func _create_overlay() -> void:
	if overlay_layer:
		return
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 128

	overlay_rect = ColorRect.new()
	overlay_rect.color = Color(1, 1, 1, 1)
	overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_rect.material = ShaderMaterial.new()
	overlay_rect.material.shader = pixel_shader
	overlay_rect.anchor_left = 0.0
	overlay_rect.anchor_top = 0.0
	overlay_rect.anchor_right = 1.0
	overlay_rect.anchor_bottom = 1.0
	overlay_rect.offset_left = 0.0
	overlay_rect.offset_top = 0.0
	overlay_rect.offset_right = 0.0
	overlay_rect.offset_bottom = 0.0
	overlay_rect.size = get_viewport().size
	call_deferred("_update_shader_viewport")

	overlay_layer.add_child(overlay_rect)
	get_tree().root.call_deferred("add_child", overlay_layer)


func _on_viewport_resized() -> void:
	if overlay_rect and get_viewport():
		overlay_rect.size = get_viewport().size
		_update_shader_viewport()


func _update_shader_viewport() -> void:
	if overlay_rect and overlay_rect.material:
		overlay_rect.material.set_shader_parameter("viewport_size", get_viewport().size)
