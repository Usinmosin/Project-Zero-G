class_name StationToolRack
extends VBoxContainer

# 工作站工具架：不限格数，只接受 ToolData 且 station_tags 匹配。
# 工具从仓库/背包移入，卸下放回仓库；品质由 StationToolService 聚合。

signal changed

var _station_id: String = "workbench"
var _owner: Node = null
var _installed_box: HFlowContainer = null
var _owned_box: HFlowContainer = null
var _summary: Label = null
var _status: Label = null
var _kit_button: Button = null
var _kit_menu: PopupMenu = null


func setup(station_id: String, owner: Node = null) -> void:
	_station_id = station_id
	_owner = owner
	add_theme_constant_override("separation", 4)
	_build()
	refresh()


func _build() -> void:
	var title := Label.new()
	title.text = "工具架（不限格，拖入/双击安装，点击卸下）"
	title.add_theme_font_size_override("font_size", 12)
	title.modulate = Color(0.7, 0.8, 0.9)
	add_child(title)

	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 11)
	_summary.modulate = Color(0.7, 0.95, 0.8)
	add_child(_summary)

	var installed_scroll := ScrollContainer.new()
	installed_scroll.custom_minimum_size = Vector2(0, 52)
	installed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(installed_scroll)
	_installed_box = HFlowContainer.new()
	_installed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_installed_box.add_theme_constant_override("h_separation", 6)
	_installed_box.add_theme_constant_override("v_separation", 4)
	_installed_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_installed_box.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)
	installed_scroll.add_child(_installed_box)

	add_child(_label("可用工具（双击/拖动安装）", 10, Color(1, 1, 1, 0.5)))
	var owned_scroll := ScrollContainer.new()
	owned_scroll.custom_minimum_size = Vector2(0, 54)
	owned_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(owned_scroll)
	_owned_box = HFlowContainer.new()
	_owned_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_box.add_theme_constant_override("h_separation", 6)
	_owned_box.add_theme_constant_override("v_separation", 4)
	owned_scroll.add_child(_owned_box)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 11)
	_status.modulate = Color(1, 1, 1, 0.62)
	add_child(_status)

	_kit_button = Button.new()
	_kit_button.text = "拆解工具套件…"
	_kit_button.custom_minimum_size = Vector2(0, 26)
	_kit_button.add_theme_font_size_override("font_size", 11)
	_kit_button.pressed.connect(_open_kit_menu)
	add_child(_kit_button)
	_kit_menu = PopupMenu.new()
	add_child(_kit_menu)
	_kit_menu.id_pressed.connect(_on_kit_selected)


func refresh() -> void:
	if _installed_box == null:
		return
	_clear(_installed_box)
	_clear(_owned_box)
	var profile := GameState.profile
	if profile == null:
		return
	var installed := StationToolService.ids(profile, _station_id)
	for i in range(installed.size()):
		var tool := ContentRegistry.get_item(installed[i]) as ToolData
		if tool == null:
			continue
		var button := Button.new()
		button.text = "%s（%s）" % [tool.display_name, tool.qualities_text()]
		button.custom_minimum_size = Vector2(0, 24)
		button.add_theme_font_size_override("font_size", 10)
		button.tooltip_text = "点击卸下\n%s" % tool.description
		button.pressed.connect(_on_uninstall.bind(i))
		_installed_box.add_child(button)

	var quality_map := StationToolService.qualities(profile, _station_id)
	if quality_map.is_empty():
		_summary.text = "当前品质：无"
	else:
		var parts: Array[String] = []
		for key in quality_map:
			parts.append("%s %d" % [key, int(quality_map[key])])
		_summary.text = "当前品质：" + "  ·  ".join(parts)

	_refresh_kit_button()

	for stack in _owned_stacks(profile):
		var tool := stack.item as ToolData
		if tool == null or not tool.accepts_station(_station_id):
			continue
		if installed.has(tool.id):
			continue
		var chip := StationToolChip.new()
		chip.setup(tool)
		chip.activated.connect(_on_install_chip)
		_owned_box.add_child(chip)


func _refresh_kit_button() -> void:
	if _kit_button == null or _kit_menu == null:
		return
	_kit_menu.clear()
	var count := 0
	var seen := {}
	for tool_id in StationToolService.ids(GameState.profile, _station_id):
		var tool := ContentRegistry.get_item(tool_id) as ToolData
		if tool != null and tool.is_kit and not seen.has(tool_id):
			seen[tool_id] = true
			_kit_menu.add_item(tool.display_name, count)
			_kit_menu.set_item_metadata(count, tool_id)
			count += 1
	for stack in _owned_stacks(GameState.profile):
		var tool := stack.item as ToolData
		if tool != null and tool.is_kit and not seen.has(tool.id):
			seen[tool.id] = true
			_kit_menu.add_item(tool.display_name, count)
			_kit_menu.set_item_metadata(count, tool.id)
			count += 1
	_kit_button.disabled = count == 0


func _open_kit_menu() -> void:
	_refresh_kit_button()
	if _kit_menu.item_count == 0:
		return
	_kit_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(220, 12 * 24)))


func _on_kit_selected(id: int) -> void:
	var tool_id := str(_kit_menu.get_item_metadata(id))
	_status.text = StationToolService.disassemble_kit(GameState.profile, tool_id)
	_after_change()


func _owned_stacks(profile: Profile) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for list in [profile.stash, profile.backpack]:
		for stack in list:
			if stack != null and stack.item is ToolData:
				out.append(stack)
	return out


func _on_install_chip(tool_id: String, _tool_type: String) -> void:
	_install(tool_id)


func _on_uninstall(index: int) -> void:
	var message := StationToolService.uninstall(GameState.profile, _station_id, index)
	_status.text = message
	_after_change()


func _install(tool_id: String) -> void:
	var message := StationToolService.install(GameState.profile, _station_id, tool_id)
	_status.text = message
	_after_change()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if str(data.get("source", "")) != "tool":
		return false
	var tool := ContentRegistry.get_item(str(data.get("tool_id", ""))) as ToolData
	return StationToolService.can_accept(GameState.profile, _station_id, tool)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if typeof(data) == TYPE_DICTIONARY:
		_install(str(data.get("tool_id", "")))


func _after_change() -> void:
	changed.emit()
	if _owner != null and _owner.has_method("_persist"):
		_owner._persist()
	refresh()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.modulate = color
	return label


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
