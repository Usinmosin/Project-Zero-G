class_name LootContainer
extends StaticBody3D

# 可搜索容器：挂 LootPoolData.tres；E 搜索时复用 LootWindow。
# 只实现 LootWindow 需要的 get_loot_items/take_item/add_loot_item 接口。

@export var pool: LootPoolData
@export var display_name: String = "补给箱"
@export var generate_on_ready: bool = true
@export var collision_layer_value: int = 16

@export_group("实例覆盖（留空/-1 用池子默认）")
@export var loot_table_override: LootTableData
@export var valuable_table_override: LootTableData
@export var valuable_chance_override: float = -1.0
@export var count_multiplier_override: float = -1.0
@export var max_total_stacks_override: int = -1
@export var empty_chance_override: float = -1.0

var loot_items: Array[ItemStack] = []
var _opened_once: bool = false


func _effective_pool() -> LootPoolData:
	var p := LootPoolData.effective(
		pool, loot_table_override, valuable_table_override,
		valuable_chance_override, count_multiplier_override,
		max_total_stacks_override, empty_chance_override,
	)
	var mods := TurnService.get_current_loot_modifiers()
	p.count_multiplier *= float(mods.get("count_mult", 1.0))
	p.valuable_chance = clampf(p.valuable_chance * float(mods.get("valuable_mult", 1.0)), 0.0, 1.0)
	return p


func _ready() -> void:
	add_to_group("loot_container")
	add_to_group("interactable")
	collision_layer = collision_layer_value
	collision_mask = 0
	if generate_on_ready:
		loot_items = LootService.roll_pool(_effective_pool())
	_apply_visual_state()


func open_loot() -> void:
	_opened_once = true
	_apply_visual_state()
	var ui = get_tree().get_first_node_in_group("loot_window")
	if ui != null and ui.has_method("open_loot"):
		ui.open_loot(self)


func get_display_name() -> String:
	return display_name


func get_interact_label() -> String:
	if loot_items.is_empty() and _opened_once:
		return ""
	var suffix := "（已搜过）" if _opened_once else ""
	return "搜刮 %s%s" % [display_name, suffix]


func get_interact_position() -> Vector3:
	return global_position + Vector3.UP * 0.7


func get_loot_items() -> Array[ItemStack]:
	return loot_items


func take_item(index: int, amount: int = 1) -> int:
	if index < 0 or index >= loot_items.size():
		return 0
	var stack := loot_items[index]
	if stack == null or stack.item == null:
		return 0
	var take := mini(maxi(amount, 1), stack.count)
	stack.count -= take
	if stack.count <= 0:
		loot_items.remove_at(index)
	_apply_visual_state()
	return take


func add_loot_item(item: ItemData, count: int = 1) -> void:
	if item == null or count <= 0:
		return
	for stack in loot_items:
		if stack.item == item and stack.item.max_stack > 1 and stack.count < stack.item.max_stack:
			var moved := mini(stack.item.max_stack - stack.count, count)
			stack.count += moved
			count -= moved
			if count <= 0:
				return
	var new_stack := ItemStack.new()
	new_stack.item = item
	new_stack.count = count
	loot_items.append(new_stack)


func add_loot_stack(stack: ItemStack) -> void:
	if stack != null and stack.item != null:
		add_loot_item(stack.item, stack.count)


func _apply_visual_state() -> void:
	var label := get_node_or_null("Label3D") as Label3D
	if label == null:
		return
	if loot_items.is_empty() and _opened_once:
		label.text = display_name + "（已搜空）"
		label.modulate = Color(1, 1, 1, 0.45)
	else:
		label.text = display_name
		label.modulate = Color(1, 1, 1, 0.9)
