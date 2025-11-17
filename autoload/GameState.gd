class_name GameStateController
extends Node

signal run_started
signal run_ended
signal score_changed(new_score: int)
signal player_died

var score: int = 0
var run_time: float = 0.0
var slow_time_scale: float = 1.0
var _run_active: bool = false
var kill_streak := 0
var kill_streak_timer := 0.0
var kill_streak_decay_time := 3.0  # Streak resets after 3 seconds without kills


func _process(delta: float) -> void:
	if _run_active:
		run_time += delta * slow_time_scale
		# Decay kill streak if no kills for a while
		if kill_streak > 0:
			kill_streak_timer -= delta
			if kill_streak_timer <= 0.0:
				kill_streak = 0


func start_run() -> void:
	_run_active = true
	run_time = 0.0
	score = 0
	kill_streak = 0
	kill_streak_timer = 0.0
	slow_time_scale = 1.0
	run_started.emit()


func end_run() -> void:
	if not _run_active:
		return
	_run_active = false
	run_ended.emit()


func register_kill(points: int = 10) -> void:
	score += points
	kill_streak += 1
	kill_streak_timer = kill_streak_decay_time  # Reset decay timer
	score_changed.emit(score)


func get_kill_streak() -> int:
	return kill_streak


func apply_slowmo(enable: bool, factor: float = 0.4) -> void:
	slow_time_scale = factor if enable else 1.0
	Engine.time_scale = slow_time_scale


func notify_player_death() -> void:
	player_died.emit()
	end_run()

