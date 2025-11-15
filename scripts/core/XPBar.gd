extends Control

@onready var progress: ProgressBar = $ProgressBar
@onready var label: Label = $Label
@onready var flash_rect: ColorRect = $Flash
@onready var level_system: Node = get_node("/root/LevelSystem")


func _ready() -> void:
	level_system.xp_changed.connect(_on_xp_changed)
	level_system.level_up.connect(_on_level_up)
	_on_xp_changed(level_system.current_xp, level_system.xp_to_next, level_system.level)
	flash_rect.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_xp_changed(current: int, required: int, level: int) -> void:
	progress.max_value = required
	progress.value = current
	label.text = "LEVEL %d" % level


func _on_level_up(_level: int) -> void:
	_flash()


func _flash() -> void:
	flash_rect.visible = true
	flash_rect.color = Color(1, 1, 1, 0.5)
	var tween := create_tween()
	tween.tween_property(flash_rect, "modulate:a", 0.0, 0.25)
	tween.finished.connect(func():
		flash_rect.visible = false)

