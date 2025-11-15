extends Node

const CLICK_STREAM: AudioStream = preload("res://assets/sound/buttonclick.wav")

var click_player: AudioStreamPlayer

func _ready() -> void:
	click_player = AudioStreamPlayer.new()
	click_player.stream = CLICK_STREAM
	click_player.bus = "SFX"
	add_child(click_player)


func play_click() -> void:
	if click_player:
		click_player.play()

