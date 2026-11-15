class_name QuickUseBar
extends Control

# 1-0 快捷物品栏：绑定物品后按数字使用；有图标显示图标，无图标显示名字。

const SLOT_COUNT := 10

var _slots: Array[Dictionary] = []
var _status: Label = null


func _ready() -> void:
	add_to_group("quick_use_bar")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	refresh()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.name = "QuickPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_top = -96
	panel.offset_bottom = -14
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.06, 0.88)
	style.border_color = Color(0.25, 0.3, 0.38, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 2)
	panel.add_child(root)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(row)

	for i in range(SLOT_COUNT):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(60, 60)
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.08, 0.095, 0.12, 0.95)
		slot_style.border_color = Color(0.2, 0.25, 0.33, 1.0)
		slot_style.set_border_width_all(1)
		slot_style.set_corner_radius_all(3)
		slot.add_theme_stylebox_override("panel", slot_style)
		row.add_child(slot)

		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 0)
		slot.add_child(content)
		var key_label := Label.new()
		key_label.text = str((i + 1) % 10)
		key_label.add_theme_font_size_override("font_size", 10)
		key_label.modulate = Color(1, 1, 1, 0.55)
		content.add_child(key_label)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.visible = false
		content.add_child(icon)
		var name_label := Label.new()
		name_label.custom_minimum_size = Vector2(56, 0)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.add_theme_font_size_override("font_size", 10)
		content.add_child(name_label)
		_slots.append({"panel": slot, "icon": icon, "name": name_label})

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 10)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate = Color(0.85, 0.9, 0.95, 0.7)
	root.add_child(_status)


func _bindings() -> Array:
	if GameState.profile == null:
		return []
	return GameState.profile.quick_items


func refresh() -> void:
	if _slots.is_empty():
		return
	var bindings := _bindings()
	for i in range(SLOT_COUNT):
		var item_id := str(bindings[i]) if i < bindings.size() else ""
		var slot: Dictionary = _slots[i]
		var item: ItemData = ContentRegistry.get_item(item_id) if item_id != "" else null
		var icon: TextureRect = slot["icon"]
		var name_label: Label = slot["name"]
		if item == null:
			icon.visible = false
			name_label.text = "空"
			name_label.modulate = Color(1, 1, 1, 0.3)
		elif item.icon != null:
			icon.texture = item.icon
			icon.visible = true
			name_label.text = ""
		else:
			icon.visible = false
			name_label.text = item.display_name
			name_label.modulate = Color(0.9, 0.95, 1.0, 0.9)


func has_binding_for_key(key: int) -> bool:
	var index := (key - 1) % 10 if key > 0 else 9
	var bindings := _bindings()
	return index >= 0 and index < bindings.size() and str(bindings[index]) != ""


func use_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	var bindings := _bindings()
	if index >= bindings.size() or str(bindings[index]) == "":
		return
	var item_id := str(bindings[index])
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return
	var stack: ItemStack = null
	for s in player.inventory.items:
		if s != null and s.item != null and s.item.id == item_id:
			stack = s
			break
	if stack == null:
		_status.text = "快捷栏物品已用完"
		return
	var message := ConsumableUseService.use(player, stack)
	if message != "":
		_status.text = message
		GameLog.add("[快捷] " + message)
		refresh()


func bind_slot(index: int, item_id: String) -> void:
	if GameState.profile == null or index < 0 or index >= SLOT_COUNT:
		return
	var arr: Array[String] = []
	arr.assign(GameState.profile.quick_items)
	while arr.size() < SLOT_COUNT:
		arr.append("")
	arr[index] = item_id
	GameState.profile.quick_items = arr
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var index := -1
	if key >= KEY_1 and key <= KEY_9:
		index = key - KEY_1
	elif key == KEY_0:
		index = 9
	if index < 0:
		return
	if has_binding_for_key((index + 1) % 10):
		use_slot(index)
		get_viewport().set_input_as_handled()
