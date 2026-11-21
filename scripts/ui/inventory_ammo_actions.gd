class_name InventoryAmmoActions
extends RefCounted

# 背包/武器槽的弹种、弹匣退出、装填、拖拽装弹。
# 只处理数据与背包，不负责右键菜单本身。


static func inventory_count(p, item_id: String) -> int:
	if p._player == null or p._player.inventory == null:
		return 0
	var total := 0
	for stack in p._player.inventory.items:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	return total


static func weapon_ammo_id(wd: WeaponData, ws: WeaponState = null) -> String:
	if ws != null and ws.preferred_ammo_id != "":
		return ws.preferred_ammo_id
	return ContentRegistry.find_ammo_id_for_caliber(wd.caliber)


static func ensure_weapon_state(p, stack: ItemStack) -> WeaponState:
	var wd := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if wd != null and stack.weapon_state.magazine_ammo > 0 and stack.weapon_state.loaded_ammo_id == "":
		stack.weapon_state.loaded_ammo_id = weapon_ammo_id(wd)
	if wd != null and stack.weapon_state.preferred_ammo_id == "":
		stack.weapon_state.preferred_ammo_id = stack.weapon_state.loaded_ammo_id
		if stack.weapon_state.preferred_ammo_id == "":
			stack.weapon_state.preferred_ammo_id = weapon_ammo_id(wd)
	return stack.weapon_state


static func unload_backpack_weapon(p, index: int) -> void:
	if p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := ensure_weapon_state(p, stack)
	if ws.magazine_ammo <= 0:
		p._status("%s 的弹匣是空的。" % wd.display_name)
		return
	var ammo_id := ws.loaded_ammo_id if ws.loaded_ammo_id != "" else weapon_ammo_id(wd)
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null or ammo.item_type != ItemData.ItemType.AMMO:
		p._status("找不到 %s 对应的弹药。" % wd.display_name)
		return
	var count := ws.magazine_ammo
	if not p._player.inventory.can_add(ammo, count):
		p._status("背包空间不足，无法退出弹匣。")
		return
	p._player.inventory.add(ammo, count)
	ws.magazine_ammo = 0
	ws.loaded_ammo_id = ""
	p._player.inventory.inventory_changed.emit()
	if p._wc != null and p._wc._current_state == ws:
		p._wc.ammo_changed.emit(0, p._wc.get_current_max_ammo())
	p._refresh_all()
	p._status("已从 %s 退出 %d 发。" % [wd.display_name, count])


static func reload_backpack_weapon(p, index: int) -> void:
	if p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := ensure_weapon_state(p, stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		p._status("%s 弹匣已满。" % wd.display_name)
		return
	var ammo_id := weapon_ammo_id(wd, ws)
	var consumed := consume_inventory_ammo(p, ammo_id, needed)
	if consumed <= 0:
		p._status("没有可用的 %s 弹药。" % wd.display_name)
		return
	ws.magazine_ammo += consumed
	ws.loaded_ammo_id = ammo_id
	p._player.inventory.inventory_changed.emit()
	if p._wc != null and p._wc._current_state == ws:
		p._wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	p._refresh_all()
	p._status("已为 %s 装填 %d 发。" % [wd.display_name, consumed])


static func unload_weapon_slot(p, slot_index: int) -> void:
	if p._wc == null or slot_index < 0 or slot_index >= p._wc._slots.size():
		return
	var stack: ItemStack = p._wc._slots[slot_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := ensure_weapon_state(p, stack)
	if ws.magazine_ammo <= 0:
		p._status("%s 的弹匣是空的。" % wd.display_name)
		return
	var ammo_id := ws.loaded_ammo_id if ws.loaded_ammo_id != "" else weapon_ammo_id(wd)
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null or ammo.item_type != ItemData.ItemType.AMMO:
		p._status("找不到 %s 对应的弹药。" % wd.display_name)
		return
	var count := ws.magazine_ammo
	if p._player == null or not p._player.inventory.can_add(ammo, count):
		p._status("背包空间不足，无法退出弹匣。")
		return
	p._player.inventory.add(ammo, count)
	ws.magazine_ammo = 0
	ws.loaded_ammo_id = ""
	p._player.inventory.inventory_changed.emit()
	if p._wc._current_state == ws:
		p._wc.ammo_changed.emit(0, p._wc.get_current_max_ammo())
	p._refresh_all()
	p._status("已从 %s 退出 %d 发。" % [wd.display_name, count])


static func reload_weapon_slot(p, slot_index: int) -> void:
	if p._wc == null or slot_index < 0 or slot_index >= p._wc._slots.size():
		return
	var stack: ItemStack = p._wc._slots[slot_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := ensure_weapon_state(p, stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		p._status("%s 弹匣已满。" % wd.display_name)
		return
	var ammo_id := weapon_ammo_id(wd, ws)
	var consumed := consume_inventory_ammo(p, ammo_id, needed)
	if consumed <= 0:
		p._status("没有可用的 %s 弹药。" % wd.display_name)
		return
	ws.magazine_ammo += consumed
	ws.loaded_ammo_id = ammo_id
	p._player.inventory.inventory_changed.emit()
	if p._wc._current_state == ws:
		p._wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	p._refresh_all()
	p._status("已为 %s 装填 %d 发。" % [wd.display_name, consumed])


static func consume_inventory_ammo(p, ammo_id: String, amount: int) -> int:
	if p._player == null or ammo_id == "" or amount <= 0:
		return 0
	var remaining := amount
	var i := 0
	while i < p._player.inventory.items.size() and remaining > 0:
		var s: ItemStack = p._player.inventory.items[i]
		if s != null and s.item != null and s.item.id == ammo_id and s.count > 0:
			var take := mini(remaining, s.count)
			s.count -= take
			remaining -= take
			if s.count <= 0:
				p._player.inventory.items.remove_at(i)
				continue
		i += 1
	return amount - remaining


static func can_reload_backpack_at(p, index: int, data: Variant) -> bool:
	if p._player == null or typeof(data) != TYPE_DICTIONARY:
		return false
	if p._active_container != null:
		return false
	if str(data.get("source", "")) != "backpack":
		return false
	if index < 0 or index >= p._player.inventory.items.size():
		return false
	var weapon_stack: ItemStack = p._player.inventory.items[index]
	if weapon_stack == null or not (weapon_stack.item is WeaponData):
		return false
	var ammo_stack = data.get("stack")
	if not (ammo_stack is ItemStack) or ammo_stack.item == null:
		return false
	if ammo_stack.item.item_type != ItemData.ItemType.AMMO:
		return false
	var wd := weapon_stack.item as WeaponData
	if ammo_stack.item.caliber != wd.caliber:
		return false
	var ws := ensure_weapon_state(p, weapon_stack)
	return AttachmentService.get_effective_mag_capacity(wd, ws) > ws.magazine_ammo


static func reload_backpack_at(p, index: int, data: Dictionary) -> void:
	if p._player == null or p._active_container != null or index < 0 or index >= p._player.inventory.items.size():
		return
	var weapon_stack: ItemStack = p._player.inventory.items[index]
	var ammo_source := str(data.get("source", ""))
	var ammo_index := int(data.get("index", -1))
	var ammo_stack: ItemStack = data.get("stack")
	if ammo_stack == null or ammo_source != "backpack":
		return
	if ammo_index < 0 or ammo_index >= p._player.inventory.items.size():
		return
	if p._player.inventory.items[ammo_index] != ammo_stack:
		return
	var wd := weapon_stack.item as WeaponData
	var ws := ensure_weapon_state(p, weapon_stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	var take := mini(needed, ammo_stack.count)
	if take <= 0:
		return
	ammo_stack.count -= take
	if ammo_stack.count <= 0:
		p._player.inventory.items.remove_at(ammo_index)
	ws.magazine_ammo += take
	ws.loaded_ammo_id = ammo_stack.item.id
	ws.preferred_ammo_id = ammo_stack.item.id
	p._player.inventory.inventory_changed.emit()
	if p._wc != null and p._wc._current_state == ws:
		p._wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	p._refresh_all()
	p._status("已为 %s 装填 %d 发。" % [wd.display_name, take])


static func apply_ammo_choice(p, ammo_id: String, stack: ItemStack) -> void:
	if stack == null:
		return
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if p._wc != null and p._wc.get_current_weapon_state() == stack.weapon_state:
		p._wc.change_ammo_type(ammo_id)
	else:
		swap_backpack_ammo(p, stack, ammo_id)
	p._refresh_all()


static func swap_backpack_ammo(p, stack: ItemStack, ammo_id: String) -> void:
	if p._player == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := ensure_weapon_state(p, stack)
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo == null or ammo.caliber != wd.caliber:
		return
	if ws.loaded_ammo_id == ammo_id and ws.magazine_ammo > 0:
		ws.preferred_ammo_id = ammo_id
		return
	var available := inventory_count(p, ammo_id)
	if available <= 0:
		p._status("没有 %s 备弹。" % ammo.display_name)
		return
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var load_count := mini(available, capacity)
	var old_id := ws.loaded_ammo_id
	var old_count := ws.magazine_ammo
	if old_count > 0 and old_id != "":
		var old_ammo := ContentRegistry.get_item(old_id) as AmmoData
		if old_ammo == null or not p._player.inventory.can_add(old_ammo, old_count):
			p._status("背包空间不足，无法退出原弹匣。")
			return
		p._player.inventory.add(old_ammo, old_count)
	consume_inventory_ammo(p, ammo_id, load_count)
	ws.magazine_ammo = load_count
	ws.loaded_ammo_id = ammo_id
	ws.preferred_ammo_id = ammo_id
	p._player.inventory.inventory_changed.emit()
	p._status("已换弹种：%s ×%d。" % [ammo.display_name, load_count])
