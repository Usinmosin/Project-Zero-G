class_name StationToolSlot
extends PanelContainer

# 工作台 / 医疗台上的工具槽（像武器配件槽一样：拖工具进来安装，点击卸下）。

signal uninstall_requested(tool_type: String)
signal choose_requested(tool_type: String)
signal drop_received(tool_type: String, data: Dictionary)

var tool_type: String = ""
var installed_id: String = ""

var _title: Label = null
var _name_label: Label = null
var _hint: Label = null
var _normal: StyleBoxFlat = null
var _filled: StyleBoxFlat = null
var _drop_hi: StyleBoxFlat = null


func setup(type_id: String, title: String) -> void:
	tool_type = type_id
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(200, 54)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_normal = StyleBoxFlat.new()
	_normal.bg_color = Color(0.06, 0.075, 0.1, 0.95)
	_normal.border_color = Color(0.2, 0.26, 0.34, 1)
	_normal.set_border_width_all(1)
	_normal.set_corner_radius_all(4)
	_normal.content_margin_left = 8
	_normal.content_margin_right = 8
	_normal.content_margin_top = 4
	_normal.content_margin_bottom = 4
	_filled = _normal.duplicate() as StyleBoxFlat
	_filled.border_color = Color(0.93, 0.65, 0.25, 0.9)
	_drop_hi = _normal.duplicate() as StyleBoxFlat
	_drop_hi.bg_color = Color(0.12, 0.14, 0.18, 1)
	_drop_hi.border_color = Color(0.35, 0.85, 0.55, 1)
	add_theme_stylebox_override("panel", _normal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	add_child(vbox)
	_title = Label.new()
	_title.text = title
	_title.add_theme_font_size_override("font_size", 11)
	_title.modulate = Color(1, 1, 1, 0.6)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title)
	_name_label = Label.new()
	_name_label.text = "空"
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_name_label)
	_hint = Label.new()
	_hint.text = "拖工具进来 · 点击选择"
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.modulate = Color(1, 1, 1, 0.4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_hint)


func set_installed(tool_id: String, display_name: String, tooltip: String = "") -> void:
	installed_id = tool_id
	_name_label.text = display_name if tool_id != "" else "空"
	_name_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.9, 0.65) if tool_id != "" else Color(0.7, 0.75, 0.82)
	)
	_hint.text = "点击卸下" if tool_id != "" else "拖工具进来 · 点击选择"
	add_theme_stylebox_override("panel", _filled if tool_id != "" else _normal)
	tooltip_text = tooltip if tooltip != "" else (
		"已安装：%s\n点击卸下" % display_name if tool_id != ""
		else "把下方的工具拖到这里安装；点击可从列表选择"
	)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		if installed_id != "":
			uninstall_requested.emit(tool_type)
		else:
			choose_requested.emit(tool_type)
		accept_event()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if str(data.get("source", "")) != "tool":
		return false
	return str(data.get("tool_type", "")) == tool_type


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_received.emit(tool_type, data)
	add_theme_stylebox_override("panel", _filled if installed_id != "" else _normal)


func _notification(what: int) -> void:
	# 拖拽悬停时给个绿框；Godot 没有直接的 drag_enter 回调，用 mouse_entered 粗提示
	if what == NOTIFICATION_MOUSE_ENTER and _drop_hi != null and get_viewport().gui_is_dragging():
		add_theme_stylebox_override("panel", _drop_hi)
	elif what == NOTIFICATION_MOUSE_EXIT and _drop_hi != null:
		add_theme_stylebox_override("panel", _filled if installed_id != "" else _normal)
