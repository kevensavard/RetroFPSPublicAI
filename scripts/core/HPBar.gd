extends Control

@onready var progress: TextureProgressBar = $ProgressBar
@onready var label: Label = $Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_health(current: float, maximum: float) -> void:
	progress.max_value = maximum
	progress.value = clamp(current, 0.0, maximum)
	label.text = "HP %d / %d" % [int(ceil(current)), int(maximum)]

