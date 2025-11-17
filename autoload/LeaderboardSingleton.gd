extends Node

var last_submitted_name: String = ""
var last_submitted_score: int = 0
var entries: Array = []


func submit_score(player_name: String, value: int, upgrades: String = "") -> void:
	last_submitted_name = player_name
	last_submitted_score = value
	entries.append({"name": player_name, "score": value, "time": Time.get_unix_time_from_system()})
	
	# Also submit to Supabase (additive - doesn't break existing logic)
	var supabase := get_node_or_null("/root/Supabase")
	if supabase:
		supabase.insert_score(player_name, value, upgrades, Callable(self, "_on_supabase_submit_completed"))


func _on_supabase_submit_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	print("Supabase submit response:", result, " HTTP ", response_code)
	if result == OK and (response_code == 200 or response_code == 201 or response_code == 204):
		print("Score submitted to Supabase successfully")
	else:
		push_warning("Failed to submit score to Supabase: %d (HTTP %d)" % [result, response_code])


func fetch_leaderboard() -> Array:
	# Return local entries (fallback if Supabase fails)
	return entries.duplicate()


func fetch_supabase_leaderboard(callback: Callable) -> void:
	var supabase := get_node_or_null("/root/Supabase")
	if supabase:
		supabase.fetch_top_scores(10, callback)
	else:
		callback.call(ERR_UNAVAILABLE, 0, PackedStringArray(), PackedByteArray())
