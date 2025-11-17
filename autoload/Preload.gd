extends Node

# Preload critical scenes to ensure they are included in export builds
# Adjust paths if your project structure differs
const PISTOL_SCENE := preload("res://scenes/player/arms/Pistol.tscn")
const SHOTGUN_SCENE := preload("res://scenes/player/arms/Shotgun.tscn")
const SMG_SCENE := preload("res://scenes/player/arms/SMG.tscn")

func _ready() -> void:
	# No runtime logic needed; the presence of these preloads is enough
	pass
