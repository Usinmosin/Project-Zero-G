class_name StationToolChip
extends PanelContainer

# 工具架上的一件工具：可以拖到工具槽，双击也可以直接安装。

signal activated(tool_id: String, tool_type: String)

var tool_id: String = ""
var tool_type: String = ""

var _label: Label = null
var _normal: StyleBoxFlat = null
var _hover: StyleBoxFlat = null


func setup(tool: ToolData) -> void:
	tool_id = tool.id
	tool_type = tool.type_id()
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(168, 22)

	_normal = StyleBoxFlat.new()
	_normal.bg_color = Color(0.07, 0.09, 0.12, 0.95)
	_normal.border_color = Color(0.2, 0.25, 0.32, 1)
	_normal.set_border_width_all(1)
	_normal.set_corner_radius_all(3)
	_normal.content_margin_left = 6
	_normal.content_margin_right = 6
	_normal.content_margin_top = 1
	_normal.content_margin_bottom = 1
	_hover = _normal.duplicate() as StyleBoxFlat
	_hover.bg_color = Color(0.13, 0.16, 0.21, 1)
	_hover.border_color = Color(0.93, 0.65, 0.25, 0.8)
	add_theme_stylebox_override("panel", _normal)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 11)
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.text = "%s · %s" % [tool.type_name(), tool.display_name]
	add_child(_label)

	tooltip_text = "%s\n类型：%s\n品质：%s\n拖动到上方工具槽安装；双击直接安装" % [
		tool.display_name, tool.type_name(), tool.qualities_text()
	]
	mouse_entered.connect(func() -> void: add_theme_stylebox_override("panel", _hover))
	mouse_exited.connect(func() -> void: add_theme_stylebox_override("panel", _normal))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click:
		activated.emit(tool_id, tool_type)
		accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	var data := ContentRegistry.get_item(tool_id)
	if data == null:
		return null
	var preview := Label.new()
	preview.text = "  " + data.display_name + "  "
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return {"source": "tool", "tool_type": tool_type, "tool_id": tool_id}
