class_name InventoryQuickBind
extends RefCounted

# Tab 背包的“鼠标悬停 + 数字键”快捷绑定。
# 只做输入/悬停判定，实际写数据交给 QuickBindService。


static func slot_for_event(event: InputEvent) -> int:
	if not (event is InputEventKey):
		return -1
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return -1
	var code := key_event.physical_keycode
	if code == 0:
		code = key_event.keycode
	if code >= KEY_1 and code <= KEY_9:
		return code - KEY_1
	if code == KEY_0:
		return 9
	return -1


static func bind_hovered(panel, slot: int) -> String:
	if panel == null or slot < 0:
		return ""
	var item_index: int = panel.get_hovered_item_index()
	if item_index < 0:
		return ""
	var items: Array[ItemStack] = panel.get_active_items()
	if item_index >= items.size() or items[item_index] == null:
		return ""
	var message := InventoryMenuActions.bind_quick_at_index(panel, item_index, slot)
	if message == "":
		return ""
	panel.show_status(message)
	return message
