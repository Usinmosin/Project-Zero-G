class_name InventoryItemList
extends ItemList

# 局内背包列表的拖拽源/投放目标；具体逻辑委托给 InventoryPanel。

var _panel: Node = null


func _ready() -> void:
	var node := get_parent()
	while node != null:
		if node.has_method("make_backpack_drag_data"):
			_panel = node
			break
		node = node.get_parent()


func _get_drag_data(at_position: Vector2) -> Variant:
	if _panel == null:
		return null
	var row := get_item_at_position(at_position)
	if row < 0:
		return null
	var data = _panel.make_backpack_drag_data(_panel.row_to_item_index(row))
	if data == null or typeof(data) != TYPE_DICTIONARY or data.is_empty():
		return null
	var preview := Label.new()
	preview.text = "  %s  " % str(data.get("stack").item.display_name)
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return data


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if _panel == null:
		return false
	var index: int = _panel.row_to_item_index(get_item_at_position(at_position))
	if _panel.can_reload_backpack_at(index, data):
		return true
	return _panel.can_drop_on_backpack(data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _panel == null:
		return
	var index: int = _panel.row_to_item_index(get_item_at_position(at_position))
	if _panel.can_reload_backpack_at(index, data):
		_panel.reload_backpack_at(index, data)
		return
	_panel.drop_on_backpack(data)
