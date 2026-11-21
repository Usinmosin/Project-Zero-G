extends Node
class_name EquipmentComponent

# ==================== 通用装备栏组件 ====================
# 玩家和所有人形敌人共用。布局由 EquipmentLayoutData（静态数据）描述，
# 槽位内容存成 {slot_id: ItemStack}。武器、服装、头盔、防弹衣、弹挂都用同一套逻辑。
#
# 玩家：只挂 gear 槽（武器仍由 WeaponController 管理），load_from_profile = true
# 敌人：完整布局（含武器槽），由 EnemyData 在生成时填入装备

signal equipment_changed()
signal slot_changed(slot_id: String, stack: ItemStack)

@export var layout: EquipmentLayoutData
@export var load_from_profile: bool = false

var slots: Dictionary = {}   # slot_id -> ItemStack（空槽为 null）
# 部位 -> 护甲值缓存；装备/耐久变化时清空（换装、受伤掉耐久、读档、clear）
var _armor_cache: Dictionary = {}


func _ready() -> void:
	add_to_group("equipment")
	ensure_slots()
	if load_from_profile and GameState.profile != null:
		load_from_dict(GameState.profile.equipment)


# 按布局补齐槽位（不覆盖已有内容）
func ensure_slots() -> void:
	if layout == null:
		return
	for slot in layout.slots:
		if not slots.has(slot.id):
			slots[slot.id] = null


func get_slots() -> Array[EquipmentSlotData]:
	if layout == null:
		return []
	return layout.get_slots_sorted()


func get_slot_data(slot_id: String) -> EquipmentSlotData:
	if layout == null:
		return null
	return layout.find_slot(slot_id)


func get_slot_stack(slot_id: String) -> ItemStack:
	var stack = slots.get(slot_id)
	return stack as ItemStack


func get_equipped_stacks() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for slot in get_slots():
		var stack: ItemStack = get_slot_stack(slot.id)
		if stack != null:
			out.append(stack)
	return out


func can_accept(slot_id: String, stack: ItemStack) -> bool:
	return EquipmentRules.can_accept(slots, layout, slot_id, stack)


func is_slot_blocked(slot_id: String) -> bool:
	return EquipmentRules.is_slot_blocked(slots, slot_id)


func get_covering_slot(slot_id: String) -> String:
	return EquipmentRules.get_covering_slot(slots, slot_id)


# 按部位护甲值：由 GearData 的部位覆盖 + 当前耐久计算
func get_armor_for_part(part_id: String) -> float:
	if _armor_cache.has(part_id):
		return float(_armor_cache[part_id])
	var total := 0.0
	for slot in get_slots():
		var stack := get_slot_stack(slot.id)
		if stack == null or stack.item == null:
			continue
		var gear := stack.item as GearData
		if gear != null and gear.covers_part(part_id):
			total += gear.get_armor_for_part(part_id) * stack.get_gear_durability_ratio(gear)
	_armor_cache[part_id] = total
	return total


# 装备提供的状态抗性（取各装备最大值，避免无限叠加）
func get_status_resistance(effect_id: String) -> float:
	var best := 0.0
	for stack in get_equipped_stacks():
		if stack == null or stack.item == null:
			continue
		var gear := stack.item as GearData
		if gear != null:
			best = maxf(best, float(gear.status_resistance.get(effect_id, 0.0)))
	return clampf(best, 0.0, 0.9)


# 护甲吸收伤害后掉耐久；耐久为 0 后不再提供减伤
func damage_armor_for_part(part_id: String, incoming_damage: float) -> void:
	if incoming_damage <= 0.0:
		return
	var changed := false
	for slot in get_slots():
		var stack := get_slot_stack(slot.id)
		if stack == null or stack.item == null:
			continue
		var gear := stack.item as GearData
		if gear == null or not gear.covers_part(part_id):
			continue
		var current := stack.get_gear_durability(gear)
		var loss := incoming_damage * gear.durability_loss_mult
		stack.durability = maxf(current - loss, 0.0)
		changed = true
	if changed:
		_invalidate_armor_cache()
		equipment_changed.emit()


# 装备一件物品，返回被替换下来的旧物品（没有则 null）
func equip(slot_id: String, stack: ItemStack) -> ItemStack:
	if not can_accept(slot_id, stack):
		return null
	var old_stack := get_slot_stack(slot_id)
	slots[slot_id] = stack
	_notify(slot_id)
	return old_stack


# 卸下槽位，返回原物品
func unequip(slot_id: String) -> ItemStack:
	var old_stack := get_slot_stack(slot_id)
	if old_stack == null:
		return null
	slots[slot_id] = null
	_notify(slot_id)
	return old_stack


# 找第一个能放下该物品的空槽
func find_empty_slot_for(item: ItemData) -> String:
	for slot in get_slots():
		if get_slot_stack(slot.id) == null and slot.accepts(item):
			return slot.id
	return ""


# 当前使用的武器（优先主武器，其次副武器）
func get_weapon_stack() -> ItemStack:
	for slot in get_slots():
		if slot.kind == EquipmentSlotData.Kind.WEAPON_LONG or slot.kind == EquipmentSlotData.Kind.WEAPON_SIDEARM:
			var stack := get_slot_stack(slot.id)
			if stack != null:
				return stack
	return null


func clear() -> void:
	for slot in get_slots():
		slots[slot.id] = null
	_notify("")


# 序列化用：只导出非空槽
func to_dict() -> Dictionary:
	var out := {}
	for slot in get_slots():
		var stack := get_slot_stack(slot.id)
		if stack != null:
			out[slot.id] = stack
	return out


func load_from_dict(data: Dictionary) -> void:
	ensure_slots()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for slot_id in data:
		if slots.has(slot_id):
			slots[slot_id] = data[slot_id]
	_notify("")


func _notify(slot_id: String) -> void:
	_invalidate_armor_cache()
	slot_changed.emit(slot_id, get_slot_stack(slot_id))
	equipment_changed.emit()


func _invalidate_armor_cache() -> void:
	_armor_cache.clear()

# ==================== CDDA 累赘度 ====================
# 单个部位受到的累赘：所有覆盖该部位的装备相加
func get_encumbrance(part_id: String) -> int:
	var total := 0
	for stack in get_equipped_stacks():
		var gear := stack.item as GearData
		if gear != null:
			total += gear.get_encumbrance_for(part_id)
	return total


# 全身累赘（各部位相加，UI/惩罚用）
func get_total_encumbrance() -> int:
	var total := 0
	for part_id in ["head", "torso", "arms", "legs", "feet", "hands"]:
		total += get_encumbrance(part_id)
	return total


# 0.0 ~ 1.0：累赘带来的动作惩罚系数
func get_encumbrance_penalty() -> float:
	return clampf(float(get_total_encumbrance()) / 60.0, 0.0, 0.5)