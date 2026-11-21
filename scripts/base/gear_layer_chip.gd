class_name GearLayerChip
extends PanelContainer

# 基地装备栏里的一件已穿戴物品（一个"层"）。
# 左键拖动、双击卸下、右键打开菜单；悬停显示完整名字和属性。

signal activated(slot_id: String)
signal context_requested(slot_id: String)

const LAYER_NAMES := ["贴身", "基础", "外套", "挂载"]

var slot_id: String = ""
var stack: ItemStack = null

var _label: Label = null
var _normal: StyleBoxFlat = null
var _hover: StyleBoxFlat = null


func setup(p_slot_id: String, p_stack: ItemStack) -> void:
	slot_id = p_slot_id
	stack = p_stack
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 20)

	_normal = StyleBoxFlat.new()
	_normal.bg_color = Color(0.09, 0.11, 0.15, 0.95)
	_normal.border_color = Color(0.18, 0.22, 0.29, 1)
	_normal.set_border_width_all(1)
	_normal.set_corner_radius_all(3)
	_normal.content_margin_left = 5
	_normal.content_margin_right = 5
	_normal.content_margin_top = 1
	_normal.content_margin_bottom = 1
	_hover = _normal.duplicate() as StyleBoxFlat
	_hover.bg_color = Color(0.15, 0.18, 0.24, 1)
	_hover.border_color = Color(0.93, 0.65, 0.25, 0.85)
	add_theme_stylebox_override("panel", _normal)

	var gear := stack.item as GearData
	var tag := layer_name(gear.layer if gear != null else 1)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 11)
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.text = "%s  %s" % [tag, stack.item.display_name]
	add_child(_label)

	tooltip_text = _build_tooltip()
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func layer_name(layer: int) -> String:
	return LAYER_NAMES[clampi(layer, 0, LAYER_NAMES.size() - 1)]


func _build_tooltip() -> String:
	if stack == null or stack.item == null:
		return ""
	var lines: PackedStringArray = PackedStringArray()
	lines.append(stack.item.display_name)
	var gear := stack.item as GearData
	if gear != null:
		lines.append("层：%s（%d）" % [layer_name(gear.layer), gear.layer])
		if not gear.covers.is_empty():
			lines.append("覆盖：" + " / ".join(gear.covers))
		if gear.armor_value > 0.0:
			lines.append("护甲 %.0f" % gear.armor_value)
			if gear.max_durability > 0.0:
				lines.append("耐久 %.0f / %.0f" % [stack.get_gear_durability(gear), gear.max_durability])
		lines.append("累赘 %d" % gear.encumbrance)
		if stack.is_container():
			lines.append("容器 %.1f / %.1f kg" % [stack.get_contents_volume(), gear.storage_max_weight])
	lines.append("重量 %.2f · 价值 ¥%d" % [stack.item.weight, stack.item.base_value])
	lines.append("左键拖动 · 双击卸下 · 右键菜单")
	return "\n".join(lines)


func _on_hover(entered: bool) -> void:
	if _hover == null or _normal == null:
		return
	add_theme_stylebox_override("panel", _hover if entered else _normal)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click:
		activated.emit(slot_id)
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		context_requested.emit(slot_id)
		accept_event()


# 拖到仓库/背包/其它部位：复用基地现有的 "gear" 拖拽数据
func _get_drag_data(_at_position: Vector2) -> Variant:
	if stack == null or stack.item == null:
		return null
	var preview := Label.new()
	preview.text = "  " + stack.item.display_name + "  "
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return {"source": "gear", "slot_id": slot_id, "index": -1, "stack": stack}
