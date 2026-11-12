class_name ItemDropZone
extends PanelContainer

# 容器投放区：仓库 / 背包。拖拽落点判定与转发都在这里，具体增删由基地脚本处理。

signal dropped(zone: String, data: Dictionary)

@export var zone: String = "stash"


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return can_accept(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	handle_drop(data)


# 是否接受这次拖拽（供行等子控件转发时复用）
func can_accept(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var source := str(data.get("source", ""))
	if source == "" or source == zone:
		return false
	if zone == "stash":
		return source == "backpack" or source.begins_with("slot") or source == "gear"
	if zone == "backpack":
		return source == "stash" or source.begins_with("slot")
	return false


func handle_drop(data: Variant) -> void:
	if not can_accept(data):
		return
	dropped.emit(zone, data)
