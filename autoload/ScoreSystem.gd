extends Node

var score: int = 0
var multiplier: float = 1.0


func reset() -> void:
	score = 0
	multiplier = 1.0


func add_score(amount: int) -> void:
	score += int(amount * multiplier)


func add_kill_reward() -> void:
	add_score(100)
	multiplier = min(multiplier + 0.05, 5.0)


func add_wave_bonus(wave: int, early_clear: bool) -> void:
	if early_clear:
		add_score(500 + wave * 100)
	else:
		add_score(150 + wave * 50)
	multiplier = 1.0

