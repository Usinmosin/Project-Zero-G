class_name InsuranceService

# 武器/穿戴物保险的报价与可投保清单。
# 只负责静态计算；保费扣除、理赔、回合推进在 TurnService。

const PREMIUM_RATIO := 0.12
const MIN_PREMIUM := 10


static func get_insurable_items(profile: Profile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	var mode := int(profile.death_drop_mode)
	if mode == 2:
		return out

	# ALL：已装备武器/穿戴物都会掉；EQUIPMENT_KEPT：只保背包里会掉的武器/装备
	if mode == 0:
		for i in range(profile.equipped_weapons.size()):
			var stack: ItemStack = profile.equipped_weapons[i]
			if stack == null or stack.item == null or not (stack.item is WeaponData):
				continue
			out.append(_entry("weapon:%d" % i, "武器槽 %d" % (i + 1), stack))

		if typeof(profile.equipment) == TYPE_DICTIONARY:
			for slot_id in profile.equipment:
				var stack = profile.equipment[slot_id]
				if stack == null or not (stack is ItemStack) or stack.item == null:
					continue
				var gear := stack.item as GearData
				if gear == null:
					continue
				out.append(_entry("equipment:%s" % str(slot_id), "装备 · %s" % gear.display_name, stack))

	# 背包里可装备的武器/穿戴物：两种掉落模式都会掉
	for i in range(profile.backpack.size()):
		var stack: ItemStack = profile.backpack[i]
		if stack == null or stack.item == null:
			continue
		if stack.item is WeaponData or stack.item is GearData:
			out.append(_entry("backpack:%d" % i, "背包 · %s" % stack.item.display_name, stack))
	return out


static func premium_for(stack: ItemStack) -> int:
	if stack == null or stack.item == null:
		return 0
	var condition := _condition(stack)
	return maxi(MIN_PREMIUM, roundi(float(stack.item.base_value) * PREMIUM_RATIO * condition))


static func quote(items: Array[Dictionary], sources: Array[String]) -> int:
	var total := 0
	for entry in items:
		if sources.has(str(entry.get("source", ""))):
			total += int(entry.get("premium", 0))
	return total


static func find_entry(items: Array[Dictionary], source: String) -> Dictionary:
	for entry in items:
		if str(entry.get("source", "")) == source:
			return entry
	return {}


static func _entry(source: String, slot_label: String, stack: ItemStack) -> Dictionary:
	return {
		"source": source,
		"slot_label": slot_label,
		"stack": stack,
		"display_name": stack.item.display_name,
		"value": int(stack.item.base_value),
		"premium": premium_for(stack),
		"condition": _condition(stack),
	}


static func _condition(stack: ItemStack) -> float:
	if stack == null or stack.item == null:
		return 1.0
	if stack.item is WeaponData:
		var weapon := stack.item as WeaponData
		if stack.weapon_state != null and weapon.max_durability > 0.0:
			var ratio := clampf(stack.weapon_state.current_durability / weapon.max_durability, 0.0, 1.0)
			if weapon.action_durability_enabled():
				ratio = minf(ratio, weapon.get_action_ratio(stack.weapon_state.action_current(weapon)))
			return clampf(ratio, 0.5, 1.0)
		return 1.0
	var gear := stack.item as GearData
	if gear != null and gear.max_durability > 0.0:
		return clampf(stack.get_gear_durability_ratio(gear), 0.5, 1.0)
	return 1.0
