class_name InventoryEquipActions
extends RefCounted

# 背包/装备槽之间的装备、卸下、互换、拖放动作。
# 状态仍由 InventoryPanel 持有；这里只处理规则和调用顺序。


static func drop_on_backpack(p, data) -> void:
	var source := str(data.get("source", ""))
	if source.begins_with("slot"):
		p._wc.unequip_slot_to_backpack(int(source.substr(4)))
		p._refresh_all()
	elif source == "gear":
		unequip_gear(p, str(data.get("slot_id", "")))


static func on_weapon_slot_dropped(p, slot_index: int, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))
	if source == "backpack":
		weapon_at_slot(p, index, slot_index)
	elif source.begins_with("slot"):
		var from_slot := int(source.substr(4))
		if from_slot != slot_index:
			swap_weapon_slots(p, from_slot, slot_index)


static func on_gear_slot_dropped(p, slot_id: String, data: Dictionary) -> void:
	if p._equipment == null or p._player == null:
		return
	if str(data.get("source", "")) != "backpack":
		return
	var index := int(data.get("index", -1))
	if index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or stack.item == null:
		return
	if p._equipment.layout == null:
		return
	var slot: EquipmentSlotData = p._equipment.layout.find_slot(slot_id)
	if slot == null or not slot.accepts(stack.item):
		p._status("这个物品不能放进该装备槽。")
		return
	if not p._equipment.can_accept(slot_id, stack):
		p._status("该部位已被身体装备覆盖，不能穿装备。")
		return
	p._player.inventory.items.remove_at(index)
	p._player.inventory.inventory_changed.emit()
	var old: ItemStack = p._equipment.equip(slot_id, stack)
	p._refresh_all()
	p._status("已装备 %s。" % stack.item.display_name)
	if old != null and p._player.inventory.add(old.item, old.count, old.weapon_state) != 0:
		p._status("换下的装备无法放回背包，已丢失。")


static func weapon_at_slot(p, index: int, slot_index: int) -> void:
	if p._player == null or p._wc == null:
		return
	if index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if slot_index in [0, 1] and wd.weapon_class != WeaponData.WeaponClass.LONG:
		p._status("这个槽位只能放长枪。")
		return
	if slot_index == 2 and not wd.is_pistol():
		p._status("这个槽位只能放带手枪标签的武器。")
		return
	if slot_index == 3 and not wd.is_melee():
		p._status("这个槽位只能放近战武器。")
		return
	if p._wc._slots[slot_index] != null:
		p._status("目标武器槽已被占用。")
		return
	ensure_weapon_state_full(p, stack)
	p._player.inventory.items.remove_at(index)
	p._player.inventory.inventory_changed.emit()
	p._wc._slots[slot_index] = stack
	p._wc._switch_to(slot_index)
	p._refresh_all()


static func ensure_weapon_state_full(p, stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData) or stack.weapon_state != null:
		return
	var wd := stack.item as WeaponData
	stack.weapon_state = WeaponState.new()
	stack.weapon_state.magazine_ammo = wd.max_ammo
	stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	stack.weapon_state.current_durability = wd.max_durability


static func swap_weapon_slots(p, from_slot: int, to_slot: int) -> void:
	if p._wc == null or from_slot == to_slot:
		return
	if p._wc._current_index == from_slot or p._wc._current_index == to_slot:
		return
	var from_stack: ItemStack = p._wc._slots[from_slot]
	var to_stack: ItemStack = p._wc._slots[to_slot]
	if from_stack == null or not (from_stack.item is WeaponData):
		return
	if to_stack == null:
		return
	if to_slot in [0, 1] and (from_stack.item as WeaponData).weapon_class != WeaponData.WeaponClass.LONG:
		return
	if to_slot == 2 and not (from_stack.item as WeaponData).is_pistol():
		return
	if to_slot == 3 and not (from_stack.item as WeaponData).is_melee():
		return
	p._wc._slots[from_slot] = to_stack
	p._wc._slots[to_slot] = from_stack
	p._refresh_all()


static func from_backpack_index(p, index: int) -> void:
	if p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or stack.item == null:
		return
	if stack.item is WeaponData:
		weapon_from_index(p, index)
	elif stack.item is GearData:
		if p._equipment == null:
			return
		var slot_id: String = p._equipment.find_empty_slot_for(stack.item)
		if slot_id == "":
			p._status("没有空装备槽。")
			return
		p._player.inventory.items.remove_at(index)
		p._player.inventory.inventory_changed.emit()
		p._equipment.equip(slot_id, stack)
		p._refresh_all()
		p._status("已装备 %s。" % stack.item.display_name)


static func weapon_from_index(p, index: int) -> void:
	if p._player == null or p._wc == null:
		return
	var inv: Inventory = p._player.inventory
	if index < 0 or index >= inv.items.size():
		return
	var stack: ItemStack = inv.items[index]
	if not (stack.item is WeaponData):
		return
	if p._wc.equip_from_backpack(stack):
		inv.items.remove_at(index)
		inv.inventory_changed.emit()
		p._refresh_all()


static func unequip_gear(p, slot_id: String) -> void:
	if p._equipment == null:
		return
	var stack: ItemStack = p._equipment.get_slot_stack(slot_id)
	if stack == null:
		return
	if p._player.inventory.add_stack(stack) != 0:
		p._status("背包放不下，装备仍在身上。")
		return
	p._equipment.unequip(slot_id)
	p._refresh_all()
