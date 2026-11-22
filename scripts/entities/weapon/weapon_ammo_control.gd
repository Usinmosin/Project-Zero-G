class_name WeaponAmmoControl
extends Node

# 弹种查询/切换：把 WeaponAmmoService 的纯逻辑接到当前武器和背包上。
# 控制器保留同名方法转发，HUD 调用不变。

var _c = null
var _ctx: WeaponContext = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context


func selected_ammo_id() -> String:
	if _ctx == null:
		return ""
	return WeaponAmmoService.selected_ammo_id(_ctx.data, _ctx.state)


func selected_ammo_name() -> String:
	if _ctx == null:
		return ""
	return WeaponAmmoService.selected_ammo_name(_ctx.data, _ctx.state)


func compatible_ammo_ids() -> Array[String]:
	if _ctx == null:
		return []
	return WeaponAmmoService.compatible_ammo_ids(_ctx.data)


func count_inventory_ammo(ammo_id: String) -> int:
	if _ctx == null:
		return 0
	return WeaponAmmoService.count_in_inventory(_ctx.inventory, ammo_id)


func owned_compatible_ammo_ids() -> Array[String]:
	if _ctx == null:
		return []
	return WeaponAmmoService.owned_compatible_ammo_ids(_ctx.data, _ctx.state, _ctx.inventory)


func change_ammo_type(ammo_id: String) -> bool:
	if _c == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return false
	if _c.is_reloading():
		return false
	# 已经是当前实际弹种，不重复卸装
	if _ctx.state.loaded_ammo_id == ammo_id and _ctx.state.magazine_ammo > 0:
		_ctx.state.preferred_ammo_id = ammo_id
		return true
	if not WeaponAmmoService.switch_ammo_type(_ctx.data, _ctx.state, _ctx.inventory, ammo_id):
		return false
	# 从背包装填新弹种（消耗新弹，不生成）
	_c._try_reload()
	_c.ammo_changed.emit(_ctx.state.magazine_ammo, _ctx.capacity())
	return true
