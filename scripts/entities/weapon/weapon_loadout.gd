class_name WeaponLoadout
extends Node

# 武器槽位与背包交互：槽位存储、切枪校验、快捷键、拾取/装备/卸下/取走。
# 只负责“数据与槽位规则”；切枪后的视觉/换弹/瞄准刷新仍由 WeaponController 做。

signal hotkeys_changed

var slots: Array[ItemStack] = [null, null, null, null]
var current_index: int = -1

var _c = null
var _ctx: WeaponContext = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context


func current_stack() -> ItemStack:
	if current_index < 0 or current_index >= slots.size():
		return null
	return slots[current_index]


# 从存档克隆武器槽；没有快照时（F6 直接跑地图）发一把测试手枪
func bootstrap_from_profile(profile: Profile, allow_test_weapon: bool) -> void:
	if profile != null:
		for i in range(mini(slots.size(), profile.equipped_weapons.size())):
			var src_stack: ItemStack = profile.equipped_weapons[i]
			if src_stack == null:
				continue
			var new_stack := ItemStack.new()
			new_stack.item = src_stack.item
			new_stack.count = 1
			new_stack.weapon_state = src_stack.weapon_state.copy() if src_stack.weapon_state != null else WeaponState.new()
			slots[i] = new_stack

	var has_weapon := false
	for s in slots:
		if s != null:
			has_weapon = true
	if has_weapon or not allow_test_weapon:
		return
	print("[武器] 直接运行地图且未装备武器，发放测试手枪")
	var p_weapon: WeaponData = load("res://data/weapons/pistol.tres")
	if p_weapon == null:
		return
	var p_stack := ItemStack.new()
	p_stack.item = p_weapon
	p_stack.weapon_state = WeaponState.new()
	p_stack.weapon_state.magazine_ammo = p_weapon.max_ammo
	p_stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(p_weapon.caliber)
	slots[2] = p_stack


# 校验并激活槽位；返回目标 ItemStack，失败返回 null（当前槽位不变）
func activate(index: int) -> ItemStack:
	if index < 0 or index >= slots.size():
		return null
	if index == current_index:
		return null
	var stack: ItemStack = slots[index]
	if stack == null:
		return null
	var data := stack.item as WeaponData
	if data == null:
		return null
	if not slot_accepts(index, data, stack.weapon_state):
		return null
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	current_index = index
	return stack


func clear_current() -> void:
	current_index = -1


func slot_accepts(index: int, data: WeaponData, state: WeaponState = null) -> bool:
	if data == null:
		return false
	if not AttachmentService.can_equip_to_slot(data, index, state):
		if not data.is_equippable_weapon():
			print("这件工具不能当武器使用！")
		elif index in [0, 1]:
			print("槽位 ", index, " 只能放长枪！")
		elif index == 2:
			print("槽位 2 只能放带手枪标签的武器！")
		elif index == 3:
			print("槽位 3 只能放近战武器！")
		return false
	return true
# 根据武器类型/标签找槽位。allow_replace=false 时只找空槽。
func target_slot_for(data: WeaponData, allow_replace: bool, state: WeaponState = null) -> int:
	if data == null:
		return -1
	if not data.is_equippable_weapon():
		return -1
	if data.is_tool():
		if slots[3] == null:
			return 3
		return 3 if allow_replace else -1
	if data.is_melee():
		if slots[3] == null:
			return 3
		return 3 if allow_replace else -1
	# 手枪栏优先：截短步枪/冲锋枪改装都带 pistol 标签
	if AttachmentService.can_equip_to_slot(data, 2, state):
		if slots[2] == null:
			return 2
		if allow_replace:
			return 2
	# 长枪栏：基础 LONG 或有效 rifle/carbine/smg 标签
	if AttachmentService.can_equip_to_slot(data, 0, state):
		if slots[0] == null:
			return 0
		if slots[1] == null:
			return 1
		if allow_replace:
			return current_index if current_index in [0, 1] else 0
	return -1


# ==================== 快捷键 ====================
func find_slot_by_hotkey(hotkey: int) -> int:
	for i in range(slots.size()):
		var stack: ItemStack = slots[i]
		if stack != null and stack.weapon_state != null and stack.weapon_state.hotkey == hotkey:
			return i
	return -1


func get_slot_hotkey(index: int) -> int:
	if index < 0 or index >= slots.size():
		return -1
	var stack: ItemStack = slots[index]
	if stack == null or stack.weapon_state == null:
		return -1
	return stack.weapon_state.hotkey


func set_slot_hotkey(index: int, hotkey: int) -> void:
	if index < 0 or index >= slots.size():
		return
	var stack: ItemStack = slots[index]
	if stack == null:
		return
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if hotkey < -1 or hotkey > 9:
		return
	if hotkey >= 0:
		for i in range(slots.size()):
			if i == index:
				continue
			var other: ItemStack = slots[i]
			if other != null and other.weapon_state != null and other.weapon_state.hotkey == hotkey:
				other.weapon_state.hotkey = -1
	stack.weapon_state.hotkey = hotkey
	hotkeys_changed.emit()


# 新武器/旧档没有快捷键时，按 1~0 顺序自动分配
func ensure_default_hotkeys() -> void:
	var used: Dictionary = {}
	var key_order: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]
	for i in range(slots.size()):
		var stack: ItemStack = slots[i]
		if stack == null:
			continue
		if stack.weapon_state == null:
			stack.weapon_state = WeaponState.new()
		var hotkey: int = stack.weapon_state.hotkey
		if hotkey < -1 or hotkey > 9 or (hotkey >= 0 and used.has(hotkey)):
			hotkey = -1
		if hotkey < 0:
			var preferred := (i + 1) % 10
			if not used.has(preferred):
				hotkey = preferred
			else:
				for key in key_order:
					if not used.has(key):
						hotkey = key
						break
		stack.weapon_state.hotkey = hotkey
		if hotkey >= 0:
			used[hotkey] = true
	hotkeys_changed.emit()


# ==================== 拾取 / 装备 / 卸下 ====================
func try_pickup_weapon(stack: ItemStack) -> bool:
	if not (stack.item is WeaponData):
		return false
	var data := stack.item as WeaponData
	var target := target_slot_for(data, false, stack.weapon_state)
	if target == -1:
		print("槽位已满，无法拾取该武器！")
		return false
	slots[target] = stack
	print("成功拾取武器：", data.display_name)
	if current_index == -1 and _c != null:
		_c._switch_to(target)
	ensure_default_hotkeys()
	return true


func equip_from_backpack(stack: ItemStack) -> bool:
	if not (stack.item is WeaponData):
		return false
	var data := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
		stack.weapon_state.magazine_ammo = data.max_ammo
		stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(data.caliber)
		stack.weapon_state.current_durability = data.max_durability

	var target := target_slot_for(data, false, stack.weapon_state)
	if target == -1:
		target = target_slot_for(data, true, stack.weapon_state)
		if target == -1:
			return false
		var old_stack: ItemStack = slots[target]
		if old_stack != null:
			if _ctx == null or _ctx.inventory == null:
				return false
			if _ctx.inventory.add(old_stack.item, 1, old_stack.weapon_state) != 0:
				print("背包满了，无法替换武器！")
				return false

	slots[target] = stack
	print("装备武器到槽位: ", target)
	if current_index == -1 and _c != null:
		_c._switch_to(target)
	elif current_index == target and _c != null:
		_c._switch_to(-1)
		_c._switch_to(target)
	ensure_default_hotkeys()
	return true


func unequip_slot_to_backpack(index: int) -> bool:
	if index < 0 or index >= slots.size() or slots[index] == null:
		return false
	if _ctx == null or _ctx.inventory == null:
		return false
	var stack: ItemStack = slots[index]
	if _ctx.inventory.add(stack.item, 1, stack.weapon_state) != 0:
		print("背包满了，无法卸下！")
		return false
	if _c != null:
		_c.take_slot(index)
	else:
		slots[index] = null
	return true


# 直接从槽位取走（丢弃/转移用，不经过背包）；当前槽位由调用方清理
func take_slot(index: int) -> ItemStack:
	if index < 0 or index >= slots.size():
		return null
	var stack: ItemStack = slots[index]
	if stack == null:
		return null
	slots[index] = null
	if current_index == index:
		current_index = -1
	return stack
