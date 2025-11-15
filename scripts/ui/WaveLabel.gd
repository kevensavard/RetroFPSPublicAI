extends CanvasLayer

@export var flash_duration := 0.3
@export var flash_color := Color(1, 1, 1, 0.25)

@onready var label: Label = $Control/Label
@onready var flash_rect: ColorRect = $Control/Flash


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	flash_rect.visible = false
	label.text = "WAVE 1"


func set_wave(new_wave: int) -> void:
	label.text = "WAVE %d" % new_wave
	_flash()


func _flash() -> void:
	flash_rect.visible = true
	flash_rect.color = flash_color
	var tween := create_tween()
	tween.tween_property(flash_rect, "color:a", 0.0, flash_duration)
	tween.finished.connect(func():
		flash_rect.visible = false)

