class_name EquipmentRules
extends RefCounted

# 装备覆盖规则（静态函数，基地字典和 EquipmentComponent 共用）。
# 规则：
# - body 装备（gear_slot == "armor"）可用 covered_slots 覆盖 helmet / hands / legs
# - 被覆盖的装备槽不能穿装备
# - 其他部位装备的 covered_slots 一律忽略


static func get_equipment_stack(equipment: Dictionary, slot_id: String) -> ItemStack:
	return equipment.get(slot_id) as ItemStack


static func is_slot_blocked(equipment: Dictionary, slot_id: String) -> bool:
	if slot_id in ["", "armor"]:
		return false
	var body := get_equipment_stack(equipment, "armor")
	if body == null:
		return false
	var gear := body.item as GearData
	return gear != null and gear.covers_slot(slot_id)


static func get_covering_slot(equipment: Dictionary, slot_id: String) -> String:
	if is_slot_blocked(equipment, slot_id):
		return "armor"
	return ""


static func can_accept(equipment: Dictionary, layout: EquipmentLayoutData, slot_id: String, stack: ItemStack) -> bool:
	if layout == null or stack == null or stack.item == null:
		return false
	var slot := layout.find_slot(slot_id)
	if slot == null or not slot.accepts(stack.item):
		return false
	if is_slot_blocked(equipment, slot_id):
		return false

	# 穿 body 时，如果它覆盖的部位已经有装备，先拒绝（避免把已有装备顶掉/丢失）
	if slot_id == "armor":
		var gear := stack.item as GearData
		if gear != null:
			for covered in gear.get_covered_slots():
				if covered == "armor":
					continue
				var actual_slot := "helmet" if covered == "head" else covered
				if get_equipment_stack(equipment, actual_slot) != null:
					return false
	return true


static func blocked_reason(equipment: Dictionary, slot_id: String) -> String:
	if is_slot_blocked(equipment, slot_id):
		return "该部位已被身体装备覆盖，不能穿装备。"
	return ""
