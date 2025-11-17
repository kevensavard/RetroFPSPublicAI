extends Control

@onready var list_container: VBoxContainer = $Panel/VBoxContainer/ListContainer
@onready var back_button: Button = $Panel/VBoxContainer/BackButton
@onready var refresh_button: Button = $Panel/VBoxContainer/RefreshButton
@onready var upgrade_tooltip: Control = $UpgradeTooltip

var _is_loading := false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	back_button.pressed.connect(_on_back_pressed)
	if refresh_button:
		refresh_button.pressed.connect(_on_refresh_pressed)
	fetch_scores()


func fetch_scores() -> void:
	if _is_loading:
		return
	_is_loading = true
	
	# Clear existing entries
	_queue_free_children(list_container)
	
	# Show loading message
	var loading_label := Label.new()
	loading_label.text = "Loading leaderboard..."
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_container.add_child(loading_label)
	
	# Fetch from Supabase
	var leaderboard := get_node_or_null("/root/LeaderboardSingleton")
	if leaderboard and leaderboard.has_method("fetch_supabase_leaderboard"):
		leaderboard.fetch_supabase_leaderboard(Callable(self, "_on_scores_received"))
	else:
		# Fallback to local entries
		_populate_entries_local()
		_is_loading = false


func _on_scores_received(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_loading = false
	_queue_free_children(list_container)
	
	if result != OK or response_code != 200:
		var error_label := Label.new()
		error_label.text = "Failed to load leaderboard. Check connection."
		error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(error_label)
		_populate_entries_local() # Fallback to local entries
		return
	
	var json_string := body.get_string_from_utf8()
	var json := JSON.new()
	var parse_error := json.parse(json_string)
	if parse_error != OK:
		var error_label := Label.new()
		error_label.text = "Failed to parse leaderboard data."
		error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(error_label)
		_populate_entries_local()
		return
	
	var data = json.data
	if typeof(data) != TYPE_ARRAY:
		var error_label := Label.new()
		error_label.text = "Invalid leaderboard data format."
		error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(error_label)
		_populate_entries_local()
		return
	
	populate_list(data)


func populate_list(scores: Array) -> void:
	if scores.is_empty():
		var placeholder := Label.new()
		placeholder.text = "No entries yet. Finish a run!"
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(placeholder)
		return
	
	# Limit to top 10
	var limited_scores := scores.slice(0, min(10, scores.size()))
	
	var rank := 1
	for entry in limited_scores:
		var player_name: String = entry.get("player_name", "Player")
		var score_value: int = entry.get("score", 0)
		var upgrades_string: String = entry.get("upgrades", "")
		
		# Create button for hover interaction (additive enhancement)
		var item := Button.new()
		item.text = "#%d - %s - %d pts" % [rank, player_name, score_value]
		item.flat = true
		# Button text alignment is handled differently - wrap in HBoxContainer for centering if needed
		
		# Add hover signals for tooltip (additive only)
		if not upgrades_string.is_empty() and upgrade_tooltip:
			item.mouse_entered.connect(func():
				var mouse_pos := get_viewport().get_mouse_position()
				_show_tooltip(upgrades_string, mouse_pos)
			)
			item.mouse_exited.connect(_hide_tooltip)
		
		list_container.add_child(item)
		rank += 1


func _populate_entries_local() -> void:
	# Fallback to local entries if Supabase fails
	var leaderboard := get_node_or_null("/root/LeaderboardSingleton")
	if leaderboard:
		var entries: Array = leaderboard.fetch_leaderboard()
		entries = entries.duplicate()
		entries.sort_custom(func(a, b): return b.get("score", 0) < a.get("score", 0))
		
		if entries.is_empty():
			var placeholder := Label.new()
			placeholder.text = "No entries yet. Finish a run!"
			placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			list_container.add_child(placeholder)
		else:
			# Limit to top 10
			var limited_entries := entries.slice(0, min(10, entries.size()))
			var rank := 1
			for entry in limited_entries:
				var label := Label.new()
				label.text = "#%d - %s — %d pts" % [rank, entry.get("name", "Player"), entry.get("score", 0)]
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				list_container.add_child(label)
				rank += 1
	else:
		var placeholder := Label.new()
		placeholder.text = "No entries yet. Finish a run!"
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(placeholder)


func _queue_free_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()


func _on_refresh_pressed() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
	fetch_scores()


func _show_tooltip(upgrades_string: String, position: Vector2) -> void:
	if upgrade_tooltip and upgrade_tooltip.has_method("show_tooltip"):
		upgrade_tooltip.show_tooltip(upgrades_string, position)


func _hide_tooltip() -> void:
	if upgrade_tooltip and upgrade_tooltip.has_method("hide_tooltip"):
		upgrade_tooltip.hide_tooltip()


func _on_back_pressed() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
