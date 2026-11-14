class_name GearSlotView
extends PanelContainer

# 基地装备栏里的一个服装/护甲槽。
# 单击 = 卸下回仓库；从仓库/背包拖入 = 装备；也可以把槽里的装备拖回仓库。

signal clicked(slot_id: String)
signal context_requested(slot_id: String)
signal drop_received(slot_id: String, data: Dictionary)

var slot_data: EquipmentSlotData = null

@onready var _name_label: Label = %SlotNameLabel
@onready var _item_label: Label = %ItemLabel

var _stack: ItemStack = null
var _blocked: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(data: EquipmentSlotData) -> void:
	slot_data = data
	_name_label.text = data.display_name if data != null else "?"
	_refresh()


func set_stack(stack: ItemStack) -> void:
	_stack = stack
	if is_node_ready():
		_refresh()


func set_blocked(blocked: bool) -> void:
	_blocked = blocked
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	if _stack == null or _stack.item == null:
		if _blocked:
			_item_label.text = "被身体装备覆盖"
			modulate = Color(1, 0.6, 0.5, 0.7)
			tooltip_text = "身体装备覆盖了这个部位，不能穿装备。"
			return
		_item_label.text = "空"
		modulate = Color(1, 1, 1, 0.5)
		tooltip_text = ""
		return

	_item_label.text = _stack.item.display_name
	modulate = Color.WHITE
	var lines: PackedStringArray = PackedStringArray([_stack.item.display_name])
	if _stack.item.description != "":
		lines.append(_stack.item.description)
	lines.append("重量 %.2f · 价值 ¥%d" % [_stack.item.weight, _stack.item.base_value])
	var gear := _stack.item as GearData
	if gear != null and gear.armor_value > 0.0:
		lines.append("护甲值 %.0f" % gear.armor_value)
		if gear.max_durability > 0.0:
			lines.append("耐久 %.0f / %.0f" % [_stack.get_gear_durability(gear), gear.max_durability])
	if _blocked:
		lines.append("注意：该部位已被身体装备覆盖。")
	lines.append("单击卸下；右键：卸下/查看/丢弃；也可以拖回仓库")
	tooltip_text = "\n".join(lines)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _blocked and _stack == null:
				accept_event()
				return
			clicked.emit(slot_data.id if slot_data != null else "")
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			context_requested.emit(slot_data.id if slot_data != null else "")
			accept_event()


# ==================== 拖拽 ====================
func _get_drag_data(_at_position: Vector2) -> Variant:
	if _stack == null or _stack.item == null or slot_data == null:
		return null

	var preview := Label.new()
	preview.text = "  " + _stack.item.display_name + "  "
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return {"source": "gear", "slot_id": slot_data.id, "index": -1, "stack": _stack}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if _blocked:
		return false
	if typeof(data) != TYPE_DICTIONARY or slot_data == null:
		return false
	var source := str(data.get("source", ""))
	if source == "" or source == "gear":
		return false
	var stack = data.get("stack")
	if not (stack is ItemStack) or stack.item == null:
		return false
	return slot_data.accepts(stack.item)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_received.emit(slot_data.id, data)
