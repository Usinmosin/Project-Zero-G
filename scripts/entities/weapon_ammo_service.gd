class_name WeaponAmmoService
extends RefCounted

# 弹种查询/切换的纯逻辑，不依赖场景节点。
# WeaponController 负责取 Inventory 和触发换弹。


static func selected_ammo_id(wd: WeaponData, state: WeaponState) -> String:
	if wd == null or state == null:
		return ""
	var id := state.preferred_ammo_id
	if id == "":
		id = state.loaded_ammo_id
	if id == "":
		id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	return id


static func selected_ammo_name(wd: WeaponData, state: WeaponState) -> String:
	var ammo := ContentRegistry.get_item(selected_ammo_id(wd, state)) as AmmoData
	return ammo.display_name if ammo != null else ""


static func compatible_ammo_ids(wd: WeaponData) -> Array[String]:
	if wd == null:
		return []
	return ContentRegistry.get_ammo_ids_for_caliber(wd.caliber)


static func count_in_inventory(inventory: Inventory, ammo_id: String) -> int:
	if inventory == null or ammo_id == "":
		return 0
	var total := 0
	for stack in inventory.items:
		if stack != null and stack.item != null and stack.item.id == ammo_id:
			total += stack.count
	return total


static func owned_compatible_ammo_ids(wd: WeaponData, state: WeaponState, inventory: Inventory) -> Array[String]:
	var out: Array[String] = []
	for id in compatible_ammo_ids(wd):
		if count_in_inventory(inventory, id) > 0:
			out.append(id)
	var current := selected_ammo_id(wd, state)
	if current != "" and not out.has(current):
		out.push_front(current)
	return out


# 只处理“换弹种”的数据/背包部分；调用方负责随后触发 _try_reload。
# 调用前需自行处理“已经是当前实际弹种”的早退。
static func switch_ammo_type(wd: WeaponData, state: WeaponState, inventory: Inventory, ammo_id: String) -> bool:
	if wd == null or state == null:
		return false
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo == null or ammo.caliber != wd.caliber:
		return false
	if state.loaded_ammo_id != ammo_id and count_in_inventory(inventory, ammo_id) <= 0:
		return false
	if inventory == null:
		return false

	# 先把旧弹匣里的子弹退回背包；空间不够则取消整个切换
	var old_id := state.loaded_ammo_id
	var old_count := state.magazine_ammo
	if old_count > 0 and old_id != "":
		var old_ammo := ContentRegistry.get_item(old_id) as AmmoData
		if old_ammo == null or not inventory.can_add(old_ammo, old_count):
			return false
		if inventory.add(old_ammo, old_count) != 0:
			return false

	state.magazine_ammo = 0
	state.loaded_ammo_id = ""
	state.preferred_ammo_id = ammo_id
	return true
