class_name GearContainerProxy
extends Node

# 把「穿戴中的容器」包装成 LootWindow 能认识的搜刮目标。
# 只操作 ItemStack.contents，不碰装备槽本身。

var stack: ItemStack = null


func setup(target: ItemStack) -> void:
	stack = target


func get_display_name() -> String:
	if stack == null or stack.item == null:
		return "容器"
	return stack.get_display_name()


func get_loot_items() -> Array[ItemStack]:
	if stack == null:
		return []
	return stack.contents


func get_equipment_loot() -> Array:
	return []


func take_item(index: int, amount: int = 1) -> int:
	if stack == null or index < 0 or index >= stack.contents.size():
		return 0
	var taken := ItemContainerService.take_at(stack, index, amount)
	return taken.count if taken != null else 0


func add_loot_item(item: ItemData, count: int = 1) -> void:
	if stack == null or item == null or count <= 0:
		return
	ItemContainerService.store(stack, item, count)
