extends CanvasLayer

@onready var root: Control = $Root
@onready var label: Label = $Root/VBoxContainer/Label
@onready var bar: ProgressBar = $Root/VBoxContainer/ProgressBar

var tracked_boss: Node = null


func _ready() -> void:
	hide_bar()


func show_boss(boss: Node) -> void:
	_disconnect_boss()
	tracked_boss = boss
	if not boss:
		hide_bar()
		return
	if boss.has_signal("health_changed"):
		boss.health_changed.connect(_on_boss_health_changed)
	if boss.has_signal("died"):
		boss.died.connect(_on_boss_died)
	show_bar()


func _on_boss_health_changed(current: float, max_value: float) -> void:
	if max_value <= 0.0:
		return
	bar.max_value = max_value
	bar.value = clamp(current, 0.0, max_value)
	var percent := int((bar.value / max_value) * 100.0)
	label.text = "BOSS HP - %s%%" % percent


func _on_boss_died() -> void:
	hide_bar()
	_disconnect_boss()


func hide_bar() -> void:
	visible = false


func show_bar() -> void:
	visible = true


func _disconnect_boss() -> void:
	if tracked_boss:
		if tracked_boss.has_signal("health_changed") and tracked_boss.health_changed.is_connected(_on_boss_health_changed):
			tracked_boss.health_changed.disconnect(_on_boss_health_changed)
		if tracked_boss.has_signal("died") and tracked_boss.died.is_connected(_on_boss_died):
			tracked_boss.died.disconnect(_on_boss_died)
	tracked_boss = null

