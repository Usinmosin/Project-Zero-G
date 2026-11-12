class_name ItemDragCatcher
extends Control

# 全屏投放层：拖拽落在背包面板之外时，触发“丢弃”。
# 放在 Dim 之上、面板之下；面板内部由各槽位自己判断，错误区域不会落到这里。

signal dropped(data: Dictionary)

var panel_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var stack = data.get("stack")
	if not (stack is ItemStack) or stack.item == null:
		return false
	return not panel_rect.has_point(at_position)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.emit(data)
