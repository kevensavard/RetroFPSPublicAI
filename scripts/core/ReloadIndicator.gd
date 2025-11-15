extends Control

@export var fade_duration := 0.2

@onready var progress: TextureProgressBar = $TextureProgressBar

var _tween: Tween


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func start_reload(duration: float) -> void:
	if duration <= 0.0:
		return
	visible = true
	progress.value = 0.0
	progress.max_value = duration
	if _tween:
		_tween.kill()
	progress.tint_progress = Color(0.8, 0.9, 1.0, 1.0)
	_tween = create_tween()
	_tween.tween_property(progress, "value", duration, duration)
	_tween.finished.connect(_on_reload_complete)


func _on_reload_complete() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(progress, "modulate:a", 0.0, fade_duration)
	_tween.finished.connect(func():
		progress.modulate = Color.WHITE
		progress.value = 0.0
		visible = false)

