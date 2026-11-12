class_name WeaponSlot
extends PanelContainer

# 基地里的一个武器槽（0/1 长枪，2 短枪）。
# 单击已装备的槽位 = 卸下回仓库；从仓库/背包拖入 = 装备。

signal clicked(slot_index: int)
signal context_requested(slot_index: int)
signal drop_received(slot_index: int, data: Dictionary)

@export var slot_index: int = 0
@export var accepts_long: bool = true

@onready var _name_label: Label = %NameLabel
@onready var _hint_label: Label = %HintLabel

var _stack: ItemStack = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_visual()


func set_stack(stack: ItemStack) -> void:
	_stack = stack
	if is_node_ready():
		_update_visual()


func get_stack() -> ItemStack:
	return _stack


func _update_visual() -> void:
	if _stack == null or _stack.item == null:
		_name_label.text = "空槽位"
		_hint_label.text = "长枪" if accepts_long else "短枪"
		modulate = Color(1, 1, 1, 0.55)
		tooltip_text = ""
		return

	modulate = Color.WHITE
	_name_label.text = _stack.item.display_name
	tooltip_text = "单击卸下；右键：卸下/查看/丢弃"
	var wd := _stack.item as WeaponData
	if wd == null:
		_hint_label.text = "类型错误"
		return
	var mag := 0
	if _stack.weapon_state != null:
		mag = _stack.weapon_state.magazine_ammo
	_hint_label.text = "口径 %s · 弹匣 %d/%d" % [wd.caliber, mag, wd.max_ammo]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			clicked.emit(slot_index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			context_requested.emit(slot_index)
			accept_event()


# ==================== 拖拽 ====================
func _get_drag_data(_at_position: Vector2) -> Variant:
	if _stack == null or _stack.item == null:
		return null
	var preview := Label.new()
	preview.text = "  %s  " % _stack.item.display_name
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return {"source": "slot%d" % slot_index, "index": slot_index, "stack": _stack}


# ==================== 拖拽目标 ====================
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var stack = data.get("stack")
	if stack == null or not (stack is ItemStack) or stack.item == null:
		return false
	if not (stack.item is WeaponData):
		return false
	var wd := stack.item as WeaponData
	var is_long := wd.weapon_class == WeaponData.WeaponClass.LONG
	return is_long == accepts_long


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_received.emit(slot_index, data)
