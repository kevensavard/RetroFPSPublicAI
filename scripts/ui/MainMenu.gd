extends Control

@onready var button_container: VBoxContainer = $ButtonCenter/ButtonContainer
@onready var play_button: Button = $ButtonCenter/ButtonContainer/PlayButton
@onready var perks_button: Button = $ButtonCenter/ButtonContainer/PerksButton
@onready var settings_button: Button = $ButtonCenter/ButtonContainer/SettingsButton
@onready var leaderboard_button: Button = $ButtonCenter/ButtonContainer/LeaderboardButton
@onready var quit_button: Button = $ButtonCenter/ButtonContainer/QuitButton
@onready var settings_menu: Control = $SettingsMenu
@onready var meta_menu: CanvasLayer = $MetaMenu
@onready var animator: AnimationPlayer = $FadeAnimator

func _ready() -> void:
	animator.play("intro")
	play_button.pressed.connect(_on_play_pressed)
	perks_button.pressed.connect(_on_perks_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	if leaderboard_button:
		leaderboard_button.pressed.connect(_on_leaderboard_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	settings_menu.connect("back_pressed", Callable(self, "_on_settings_closed"))
	if meta_menu and meta_menu.has_signal("closed"):
		meta_menu.closed.connect(_on_meta_closed)
	_setup_button_fx(play_button)
	_setup_button_fx(perks_button)
	_setup_button_fx(settings_button)
	if leaderboard_button:
		_setup_button_fx(leaderboard_button)
	_setup_button_fx(quit_button)


func _setup_button_fx(button: Button) -> void:
	button.mouse_entered.connect(func():
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2.ONE * 1.05, 0.15))
	button.mouse_exited.connect(func():
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2.ONE, 0.15))


func _on_play_pressed() -> void:
	_play_click()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_perks_pressed() -> void:
	_play_click()
	button_container.visible = false
	if meta_menu and meta_menu.has_method("show_menu"):
		meta_menu.show_menu()


func _on_settings_pressed() -> void:
	_play_click()
	button_container.visible = false
	settings_menu.show_menu()
	animator.play("settings")


func _on_leaderboard_pressed() -> void:
	_play_click()
	get_tree().change_scene_to_file("res://scenes/ui/Leaderboard.tscn")


func _on_quit_pressed() -> void:
	_play_click()
	get_tree().quit()


func _on_settings_closed() -> void:
	animator.play_backwards("settings")
	settings_menu.hide_menu()
	button_container.visible = true


func _on_meta_closed() -> void:
	button_container.visible = true


func _play_click() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
