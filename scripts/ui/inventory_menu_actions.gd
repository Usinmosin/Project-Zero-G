class_name InventoryMenuActions
extends RefCounted

# 背包右键菜单、快捷绑定、武器槽热键菜单、菜单动作分发。


static func open_quick_bind(p, index: int) -> void:
	if p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or not (stack.item is ConsumableData or stack.item is ThrowableData):
		return
	p._quick_bind_index = index
	p._quick_menu.clear()
	for i in range(10):
		var key := (i + 1) % 10
		var current := ""
		if GameState.profile != null and i < GameState.profile.quick_items.size():
			current = str(GameState.profile.quick_items[i])
		var suffix := "（当前）" if current == stack.item.id else ""
		p._quick_menu.add_item("快捷键 %d%s" % [key, suffix], i)
		p._quick_menu.set_item_metadata(i, i)
	p._quick_menu.add_separator()
	p._quick_menu.add_item("清除该物品的快捷绑定", 10)
	p._quick_menu.set_item_metadata(10, -1)
	p._quick_menu.popup(Rect2i(p.get_viewport().get_mouse_position(), Vector2i(220, 12 * 28)))


static func on_quick_bind_selected(p, id: int) -> void:
	if p._quick_bind_index < 0 or p._player == null or GameState.profile == null:
		return
	if p._quick_bind_index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[p._quick_bind_index]
	var slot := int(p._quick_menu.get_item_metadata(id))
	if slot < 0:
		var item_id := str(stack.item.id) if stack != null and stack.item != null else ""
		QuickBindService.unbind_item(GameState.profile, item_id)
		_refresh_quickbar(p)
		p._status("已清除该物品的快捷绑定。")
		return
	var message := bind_quick_at_index(p, p._quick_bind_index, slot)
	if message != "":
		p._status(message)


static func bind_quick_at_index(p, index: int, slot: int) -> String:
	if p == null or p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return ""
	var stack: ItemStack = p._player.inventory.items[index]
	var message := QuickBindService.bind(GameState.profile, stack, slot)
	if message == "":
		return ""
	_refresh_quickbar(p)
	return message


static func _refresh_quickbar(p) -> void:
	if p == null:
		return
	var quickbar = p.get_tree().get_first_node_in_group("quick_use_bar")
	if quickbar != null and quickbar.has_method("refresh"):
		quickbar.refresh()


static func on_hotkey_requested(p, slot_index: int) -> void:
	p._hotkey_slot = slot_index
	p._hotkey_menu.clear()
	for i in range(10):
		var key := (i + 1) % 10
		p._hotkey_menu.add_item("快捷键 %d" % key, i)
		p._hotkey_menu.set_item_metadata(i, key)
	p._hotkey_menu.add_separator()
	p._hotkey_menu.add_item("清除快捷键", 10)
	p._hotkey_menu.set_item_metadata(10, -1)
	p._hotkey_menu.popup(Rect2i(p.get_viewport().get_mouse_position(), Vector2i(160, 12 * 28)))


static func on_hotkey_selected(p, id: int) -> void:
	if p._hotkey_slot < 0 or p._wc == null:
		return
	var key := int(p._hotkey_menu.get_item_metadata(id))
	p._wc.set_slot_hotkey(p._hotkey_slot, key)
	p._refresh_equipment()
	p._status("快捷键已设置：%s" % ("未绑定" if key < 0 else str(key)))


static func on_weapon_slot_context(p, slot_index: int) -> void:
	if p._wc == null or slot_index < 0 or slot_index >= p._wc._slots.size():
		return
	var stack: ItemStack = p._wc._slots[slot_index]
	if stack == null:
		return
	var wd := stack.item as WeaponData
	var actions: Array = ["unequip", "mod", "rename", "view", "drop"]
	if wd != null and not wd.is_melee():
		actions = ["unequip", "unload", "reload", "change_ammo", "mod", "rename", "view", "drop"]
	ItemUI.open_context(stack, actions, p._on_context_action.bind("weapon", slot_index))


static func on_gear_slot_context(p, slot_id: String) -> void:
	if p._equipment == null:
		return
	var stack: ItemStack = p._equipment.get_slot_stack(slot_id)
	if stack == null:
		return
	var gear_actions: Array = ["unequip", "view", "drop"]
	if stack.is_container():
		gear_actions.insert(1, "open_container")
	ItemUI.open_context(stack, gear_actions, p._on_context_action.bind("gear:" + slot_id, -1))


static func on_context_action(p, action: String, _stack: ItemStack, source: String, index: int) -> void:
	match action:
		"equip":
			if source == "backpack":
				p._equip_from_backpack_index(index)
		"unequip":
			if source == "weapon":
				p._wc.unequip_slot_to_backpack(index)
				p._refresh_all()
			elif source.begins_with("gear:"):
				p._unequip_gear(source.substr(5))
		"use":
			if source == "backpack":
				p._use_consumable(index)
		"bind_quick":
			if source == "backpack":
				p._open_quick_bind(index)
		"open_container":
			if source == "backpack":
				p._open_gear_container_from_backpack(index)
			elif source.begins_with("gear:"):
				p._open_gear_container(source.substr(5))
		"store_container":
			if source == "backpack":
				p._open_store_picker(index)
		"take_out":
			if source == "container":
				p._take_out_from_container(index)
		"install_body":
			if source == "backpack":
				p._install_body_mod(index)
		"rename_done":
			p._refresh_all()
		"unload":
			if source == "backpack":
				p._unload_backpack_weapon(index)
			elif source == "weapon":
				p._unload_weapon_slot(index)
		"reload":
			if source == "backpack":
				p._reload_backpack_weapon(index)
			elif source == "weapon":
				p._reload_weapon_slot(index)
		"change_ammo":
			context_change_ammo(p, source, index)
		"mod":
			if source == "weapon" and p._mod_panel != null:
				p._mod_panel.open(index)
		"drop":
			p._drop_item(source, index)


static func context_change_ammo(p, source: String, index: int) -> void:
	var stack: ItemStack = null
	if source == "backpack" and p._player != null and index >= 0 and index < p._player.inventory.items.size():
		stack = p._player.inventory.items[index]
	elif source == "weapon" and p._wc != null and index >= 0 and index < p._wc._slots.size():
		stack = p._wc._slots[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if wd.is_melee():
		return
	var ids: Array[String] = []
	for id in ContentRegistry.get_ammo_ids_for_caliber(wd.caliber):
		if p._inventory_count(id) > 0 or (stack.weapon_state != null and stack.weapon_state.loaded_ammo_id == id):
			ids.append(id)
	ItemUI.open_ammo_picker(stack, ids, p._apply_ammo_choice.bind(stack))
