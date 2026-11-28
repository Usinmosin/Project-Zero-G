class_name BaseEquipmentActions
extends RefCounted

# 基地装备动作：装备/卸下、槽位分配与交换、拖拽落点、丢弃。
# BaseScreen 只保留同名包装方法；Profile/Backpack 的读写仍集中在基地主屏。

const SOURCE_STASH := "stash"
const SOURCE_BACKPACK := "backpack"


# ==================== 穿着装备 ====================
static func unequip_gear_to_stash(p, slot_id: String) -> void:
	var stack = GameState.profile.equipment.get(slot_id) as ItemStack
	if stack == null:
		return
	GameState.profile.equipment.erase(slot_id)
	GameState.profile.stash.append(stack)
	p._set_status("已卸下 %s 到仓库。" % stack.item.display_name)
	p._persist()


static func on_gear_dropped(p, slot_id: String, data: Dictionary) -> void:
	if p._gear_layout == null:
		return
	var slot: EquipmentSlotData = p._gear_layout.find_slot(slot_id)
	if slot == null:
		return

	var stack = data.get("stack") as ItemStack
	if stack == null or stack.item == null:
		return
	if not slot.accepts(stack.item):
		p._set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return
	if not EquipmentRules.can_accept(GameState.profile.equipment, p._gear_layout, slot_id, stack):
		var reason := EquipmentRules.blocked_reason(GameState.profile.equipment, slot_id)
		p._set_status(reason if reason != "" else "这件装备无法放入该槽位。")
		return

	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if source == SOURCE_STASH:
		var stash: Array = GameState.profile.stash
		if index < 0 or index >= stash.size():
			return
		stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		var items: Array = p._backpack_model.items
		if index < 0 or index >= items.size():
			return
		items.remove_at(index)
	else:
		return

	place_gear(p, slot_id, stack)
	p._set_status("已装备 %s。" % stack.item.display_name)
	p._persist()


static func place_gear(p, slot_id: String, stack: ItemStack) -> void:
	var old_stack = GameState.profile.equipment.get(slot_id) as ItemStack
	GameState.profile.equipment[slot_id] = stack
	if old_stack != null:
		p._add_to_stash(old_stack.item, old_stack.count, old_stack.weapon_state)


# ==================== 右键：装备 / 卸下 / 丢弃 ====================
static func context_equip(p, source: String, index: int) -> void:
	var stack: ItemStack = p._stack_for_context(source, index)
	if stack == null or stack.item == null:
		return

	if stack.item is WeaponData:
		var wd := stack.item as WeaponData
		if not wd.is_equippable_weapon():
			p._set_status("%s 是工具，不能当武器使用。" % wd.display_name)
			return
		var slot_index := find_slot_for(wd, stack.weapon_state)
		if slot_index < 0:
			p._set_status("没有适合 %s 的武器槽。" % wd.display_name)
			return
		on_weapon_dropped(p, slot_index, {"source": source, "index": index, "stack": stack})
	elif stack.item is GearData and p._gear_layout != null:
		for slot in p._gear_layout.get_slots_sorted():
			if slot.accepts(stack.item):
				on_gear_dropped(p, slot.id, {"source": source, "index": index, "stack": stack})
				return
		p._set_status("没有合适的装备槽。")


static func context_unequip(p, source: String, index: int) -> void:
	if source == "slot":
		unequip_slot_to_stash(p, index)
	elif source.begins_with("gear:"):
		unequip_gear_to_stash(p, source.substr(5))


static func context_drop(p, source: String, index: int) -> void:
	var stack: ItemStack = p._stack_for_context(source, index)
	if stack == null or stack.item == null:
		return
	if index < 0:
		return

	if source == SOURCE_STASH:
		if index >= GameState.profile.stash.size():
			return
		GameState.profile.stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		if index >= p._backpack_model.items.size():
			return
		p._backpack_model.items.remove_at(index)
	elif source == "slot":
		if index >= GameState.profile.equipped_weapons.size():
			return
		GameState.profile.equipped_weapons[index] = null
	elif source.begins_with("gear:"):
		GameState.profile.equipment.erase(source.substr(5))
	else:
		return

	p._set_status("已丢弃 %s（灰盒占位）。" % stack.item.display_name)
	p._persist()


# ==================== 武器槽 ====================
static func equip_from_stash(p, stash_index: int) -> void:
	var stash: Array = GameState.profile.stash
	if stash_index < 0 or stash_index >= stash.size():
		return
	var stack: ItemStack = stash[stash_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if not wd.is_equippable_weapon():
		p._set_status("%s 是工具，不能当武器使用。" % wd.display_name)
		return
	var slot_index := find_slot_for(wd, stack.weapon_state)
	if slot_index < 0 or not AttachmentService.can_equip_to_slot(wd, slot_index, stack.weapon_state):
		p._set_status("没有适合 %s 的武器槽。" % wd.display_name)
		return
	stash.remove_at(stash_index)
	place_in_slot(p, slot_index, stack)
	p._set_status("已装备 %s 到槽位 %d。" % [wd.display_name, slot_index + 1])
	p._persist()


static func find_slot_for(wd: WeaponData, state: WeaponState = null) -> int:
	if wd == null or not wd.is_equippable_weapon():
		return -1
	if wd.is_tool() or wd.is_melee():
		return 3 if wd.can_equip_to_slot(3) else -1
	if AttachmentService.can_equip_to_slot(wd, 2, state) and GameState.profile.equipped_weapons[2] == null:
		return 2
	if wd.can_equip_to_slot(0) or wd.weapon_class == WeaponData.WeaponClass.LONG:
		if GameState.profile.equipped_weapons[0] == null:
			return 0
		if GameState.profile.equipped_weapons[1] == null:
			return 1
		return 0
	if AttachmentService.can_equip_to_slot(wd, 2, state):
		return 2
	return -1

static func place_in_slot(p, slot_index: int, stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if slot_index < 0 or slot_index > 3 or not AttachmentService.can_equip_to_slot(wd, slot_index, stack.weapon_state):
		p._set_status("%s 不能放进槽位 %d。" % [wd.display_name, slot_index + 1])
		return
	var old_stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	GameState.profile.equipped_weapons[slot_index] = stack
	if old_stack != null:
		GameState.profile.stash.append(old_stack)


static func unequip_slot_to_stash(p, slot_index: int) -> void:
	var stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	if stack == null or stack.item == null:
		return
	GameState.profile.equipped_weapons[slot_index] = null
	p._add_to_stash(stack.item, stack.count, stack.weapon_state)
	p._set_status("已卸下 %s 到仓库。" % stack.item.display_name)
	p._persist()


static func unequip_slot_to_backpack(p, slot_index: int) -> void:
	var stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	if stack == null or stack.item == null:
		return
	var err: int = p._backpack_model.add(stack.item, 1, stack.weapon_state)
	if err != 0:
		p._set_status("背包放不下，武器仍留在槽位。")
		return
	GameState.profile.equipped_weapons[slot_index] = null
	p._set_status("已把 %s 放进背包。" % stack.item.display_name)
	p._persist()


static func slot_accepts(slot_index: int, item: ItemData, state: WeaponState = null) -> bool:
	var wd := item as WeaponData
	if wd == null:
		return false
	return AttachmentService.can_equip_to_slot(wd, slot_index, state)


# ==================== 拖拽落点 ====================
static func on_weapon_dropped(p, slot_index: int, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if source == SOURCE_STASH:
		assign_stash_to_slot(p, index, slot_index)
	elif source == SOURCE_BACKPACK:
		assign_backpack_to_slot(p, index, slot_index)
	elif source.begins_with("slot"):
		swap_slots(p, int(source.substr(4)), slot_index)


static func on_zone_dropped(p, zone: String, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if zone == "stash":
		if source == SOURCE_BACKPACK:
			p._move_backpack_to_stash(index, -1)
		elif source.begins_with("slot"):
			unequip_slot_to_stash(p, int(source.substr(4)))
		elif source == "gear":
			unequip_gear_to_stash(p, str(data.get("slot_id", "")))
	elif zone == "backpack":
		if source == SOURCE_STASH:
			p._move_stash_to_backpack(index, -1)
		elif source.begins_with("slot"):
			unequip_slot_to_backpack(p, int(source.substr(4)))


static func assign_stash_to_slot(p, stash_index: int, slot_index: int) -> void:
	var stash: Array = GameState.profile.stash
	if stash_index < 0 or stash_index >= stash.size():
		return
	var stack: ItemStack = stash[stash_index]
	if stack == null or not (stack.item is WeaponData):
		p._set_status("这个槽位只能放武器。")
		return
	if not slot_accepts(slot_index, stack.item, stack.weapon_state):
		p._set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return
	stash.remove_at(stash_index)
	place_in_slot(p, slot_index, stack)
	p._set_status("已装备 %s 到槽位 %d。" % [stack.item.display_name, slot_index + 1])
	p._persist()


static func assign_backpack_to_slot(p, bp_index: int, slot_index: int) -> void:
	var items: Array = p._backpack_model.items
	if bp_index < 0 or bp_index >= items.size():
		return
	var stack: ItemStack = items[bp_index]
	if stack == null or not (stack.item is WeaponData):
		p._set_status("这个槽位只能放武器。")
		return
	if not slot_accepts(slot_index, stack.item, stack.weapon_state):
		p._set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return

	items.remove_at(bp_index)
	var old_stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	GameState.profile.equipped_weapons[slot_index] = stack
	if old_stack != null:
		# 换下来的武器先塞回背包，塞不下就回仓库
		if p._backpack_model.add(old_stack.item, 1, old_stack.weapon_state) != 0:
			GameState.profile.stash.append(old_stack)
	p._set_status("已从背包装备 %s 到槽位 %d。" % [stack.item.display_name, slot_index + 1])
	p._persist()


static func swap_slots(p, from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot:
		return
	var from_stack: ItemStack = GameState.profile.equipped_weapons[from_slot]
	if from_stack == null or from_stack.item == null:
		return
	if not slot_accepts(to_slot, from_stack.item, from_stack.weapon_state):
		p._set_status("%s 不能放进这个槽位。" % from_stack.item.display_name)
		return
	GameState.profile.equipped_weapons[from_slot] = GameState.profile.equipped_weapons[to_slot]
	GameState.profile.equipped_weapons[to_slot] = from_stack
	p._set_status("已交换槽位 %d 和 %d。" % [from_slot + 1, to_slot + 1])
	p._persist()
