extends Control

@onready var score_label: Label = $ScoreRow/ScoreLabel
@onready var multiplier_label: Label = $ScoreRow/MultiplierLabel
@onready var timer_label: Label = $WaveTimerLabel

var wave_manager: Node = null
var last_score: int = 0
var tween: Tween = null


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_update_labels(true)


func set_wave_manager(manager: Node) -> void:
	wave_manager = manager


func _process(_delta: float) -> void:
	_update_labels()


func _update_labels(force := false) -> void:
	var score_system := get_node_or_null("/root/ScoreSystem")
	if score_system:
		var current_score: int = score_system.score
		if force or current_score != last_score:
			last_score = current_score
			score_label.text = "SCORE: %d" % current_score
			_punch_score_label()
		multiplier_label.text = "x%.2f" % score_system.multiplier
	else:
		score_label.text = "SCORE: 0"
		multiplier_label.text = "x1.00"

	var remaining := 0.0
	if wave_manager:
		var raw_value = wave_manager.get("wave_timer_remaining")
		if typeof(raw_value) == TYPE_FLOAT or typeof(raw_value) == TYPE_INT:
			remaining = float(raw_value)
	timer_label.text = "NEXT WAVE IN %.1fs" % max(remaining, 0.0)


func _punch_score_label() -> void:
	if tween and tween.is_running():
		tween.kill()
	score_label.scale = Vector2.ONE
	tween = create_tween()
	tween.tween_property(score_label, "scale", Vector2.ONE * 1.07, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(score_label, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

