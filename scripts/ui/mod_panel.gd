class_name ModPanel
extends CanvasLayer

# 游戏内 Mod 管理：列出发现的包（res://mods + user://mods），启用/禁用、排序。
# 注意：ContentRegistry 在启动时扫描，改动需要重启游戏生效；面板里会提示。

var _list: VBoxContainer = null
var _status: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	_build_ui()
	hide()


func open() -> void:
	refresh()
	show()


func close() -> void:
	hide()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "Mod 管理"
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "启用/禁用与顺序会在下次启动游戏时生效。"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.6)
	vbox.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.modulate = Color(0.8, 0.9, 0.85)
	vbox.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	vbox.add_child(buttons)

	var folder := Button.new()
	folder.text = "打开 Mods 文件夹"
	folder.pressed.connect(ModLoader.open_mods_folder)
	buttons.add_child(folder)

	var rescan := Button.new()
	rescan.text = "重新扫描"
	rescan.pressed.connect(_on_rescan)
	buttons.add_child(rescan)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close)
	buttons.add_child(close_button)


func refresh() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var found := ModLoader.discovered
	if found.is_empty():
		_list.add_child(_label("未发现 Mod。把包放进 res://mods 或 user://mods。", 13, Color(1, 1, 1, 0.6)))
		return
	for mod in found:
		_list.add_child(_build_row(mod))
	_status.text = "已发现 %d 个包，启用 %d 个。" % [found.size(), ModLoader.mods.size()]


func _build_row(mod: Dictionary) -> Control:
	var mod_id := str(mod.get("id", ""))
	var root := str(mod.get("root", ""))
	var enabled := ModLoader.is_enabled(mod_id)
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.085, 0.11, 1.0)
	style.border_color = Color(0.22, 0.45, 0.35, 1.0) if enabled else Color(0.16, 0.2, 0.26, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(_label("%s  [%s]" % [str(mod.get("name", mod_id)), "外部" if root.begins_with("user://") else "项目内"], 14,
		Color(0.82, 0.92, 0.85) if enabled else Color(0.6, 0.65, 0.7)))
	info.add_child(_label("%s · v%s · %s" % [mod_id, str(mod.get("version", "")), root], 11, Color(1, 1, 1, 0.5)))

	var script_state := ModLoader.script_status(mod_id)
	if script_state != "none":
		var script_ok := script_state == "ok"
		var script_text := "脚本：正常" if script_ok else "脚本异常：" + ModLoader.script_error(mod_id)
		info.add_child(_label(script_text, 11, Color(0.55, 0.9, 0.65) if script_ok else Color(1, 0.45, 0.4)))
	var enabled_label := _label("已启用" if enabled else "已禁用", 12,
		Color(0.55, 0.9, 0.65) if enabled else Color(1, 0.6, 0.4))
	row.add_child(enabled_label)

	var up := Button.new()
	up.text = "↑"
	up.custom_minimum_size = Vector2(32, 28)
	up.pressed.connect(func(): ModLoader.move(mod_id, -1); refresh())
	row.add_child(up)

	var down := Button.new()
	down.text = "↓"
	down.custom_minimum_size = Vector2(32, 28)
	down.pressed.connect(func(): ModLoader.move(mod_id, 1); refresh())
	row.add_child(down)

	var toggle := Button.new()
	toggle.text = "禁用" if enabled else "启用"
	toggle.custom_minimum_size = Vector2(64, 28)
	toggle.pressed.connect(func(): ModLoader.set_enabled(mod_id, not enabled); refresh())
	row.add_child(toggle)
	return card


func _on_rescan() -> void:
	ModLoader.scan()
	refresh()
	_status.text = "已重新扫描；内容注册仍以启动时为准，改动需重启。"


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
