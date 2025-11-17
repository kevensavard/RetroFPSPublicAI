extends CanvasLayer

signal closed

@onready var root: Control = $Root
@onready var shard_label: Label = $Root/Panel/VBoxContainer/ShardLabel
@onready var scroll_container: ScrollContainer = $Root/Panel/VBoxContainer/ScrollContainer
@onready var upgrade_list: VBoxContainer = $Root/Panel/VBoxContainer/ScrollContainer/UpgradeList
@onready var template: HBoxContainer = $Root/Panel/VBoxContainer/ScrollContainer/UpgradeList/UpgradeTemplate
@onready var close_button: Button = $Root/Panel/VBoxContainer/CloseButton
@onready var meta := get_node("/root/MetaProgression")

func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	if template:
		template.visible = false
	if meta:
		if meta.has_signal("shards_changed") and not meta.shards_changed.is_connected(_on_shards_changed):
			meta.shards_changed.connect(_on_shards_changed)
	_populate_upgrades()
	hide_menu()


func show_menu() -> void:
	_populate_upgrades()
	root.visible = true


func hide_menu() -> void:
	root.visible = false


func _on_close_pressed() -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
	hide_menu()
	closed.emit()


func _populate_upgrades() -> void:
	if not meta:
		return
	shard_label.text = "Shards: %d" % meta.get_shards()
	for child in upgrade_list.get_children():
		if child == template:
			continue
		child.queue_free()

	for id in meta.UPGRADE_DEFS.keys():
		var entry := template.duplicate()
		entry.visible = true
		entry.name = id
		var info: VBoxContainer = entry.get_node("Info")
		var title: Label = info.get_node("UpgradeTitle")
		var desc: Label = info.get_node("UpgradeDesc")
		var button: Button = entry.get_node("BuyButton")

		var def: Dictionary = meta.UPGRADE_DEFS[id]
		var level: int = meta.get_upgrade_level(id)
		var max_level: int = def.get("max_level", 0)
		var cost: int = meta.get_upgrade_cost(id)
		var max_level_str: String = str(max_level) if max_level > 0 else "∞"
		title.text = "%s (Lv %d/%s)" % [def.label, level, max_level_str]
		desc.text = def.description

		if cost < 0:
			button.text = "MAXED"
			button.disabled = true
		else:
			button.text = "BUY (%d)" % cost
			button.disabled = meta.get_shards() < cost
			button.pressed.connect(_on_buy_upgrade.bind(id))

		upgrade_list.add_child(entry)


func _on_buy_upgrade(upgrade_id: String) -> void:
	var audio := get_node_or_null("/root/UIAudio")
	if audio:
		audio.play_click()
	if meta and meta.purchase_upgrade(upgrade_id):
		_populate_upgrades()


func _on_shards_changed(_amount: int) -> void:
	if root.visible:
		_populate_upgrades()
