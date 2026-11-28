class_name QuickBindService
extends RefCounted

# 快捷栏绑定的纯数据逻辑：不依赖 UI / 玩家节点。
# 只负责把 ItemStack 的物品 id 写进 Profile.quick_items，并返回给 UI 的提示文本。

const SLOT_COUNT := 10


static func is_bindable(item: ItemData) -> bool:
	return item is ConsumableData or item is ThrowableData


static func bind(profile: Profile, stack: ItemStack, slot: int) -> String:
	if profile == null or stack == null or stack.item == null:
		return ""
	if slot < 0 or slot >= SLOT_COUNT:
		return ""
	if not is_bindable(stack.item):
		return "只有消耗品和投掷物可以绑定快捷栏。"

	var arr: Array[String] = []
	arr.assign(profile.quick_items)
	while arr.size() < SLOT_COUNT:
		arr.append("")
	var item_id := str(stack.item.id)
	# 同一物品只保留一个快捷栏位置，避免 1 和 2 都绑同一个医疗包。
	for i in range(SLOT_COUNT):
		if arr[i] == item_id:
			arr[i] = ""
	arr[slot] = item_id
	profile.quick_items = arr
	return "快捷键 %d：%s" % [(slot + 1) % 10, stack.item.display_name]


static func unbind_item(profile: Profile, item_id: String) -> bool:
	if profile == null or item_id == "":
		return false
	var arr: Array[String] = []
	arr.assign(profile.quick_items)
	var changed := false
	for i in range(arr.size()):
		if arr[i] == item_id:
			arr[i] = ""
			changed = true
	if changed:
		profile.quick_items = arr
	return changed


static func clear_slot(profile: Profile, slot: int) -> void:
	if profile == null or slot < 0 or slot >= SLOT_COUNT:
		return
	var arr: Array[String] = []
	arr.assign(profile.quick_items)
	while arr.size() < SLOT_COUNT:
		arr.append("")
	arr[slot] = ""
	profile.quick_items = arr
