class_name WeaponFireModeService
extends RefCounted

# 射击模式列表/切换的纯逻辑。
# 有效模式仍由 AttachmentService 计算（改件可覆盖）；这里只处理武器自身允许的模式。


static func available_modes(wd: WeaponData) -> Array[int]:
	var modes: Array[int] = []
	if wd == null or wd.is_melee():
		return modes
	var default_mode := WeaponData.FireMode.AUTO if wd.auto_fire else WeaponData.FireMode.SEMI
	modes.append(default_mode)
	if wd.has_special_fire_mode:
		if wd.can_toggle_single_auto:
			_add_unique(modes, WeaponData.FireMode.AUTO)
			_add_unique(modes, WeaponData.FireMode.SEMI)
		if wd.can_toggle_single_double:
			_add_unique(modes, WeaponData.FireMode.DOUBLE)
			_add_unique(modes, WeaponData.FireMode.SEMI)
	return modes


static func ensure_mode(wd: WeaponData, state: WeaponState) -> void:
	if wd == null or state == null:
		return
	var modes := available_modes(wd)
	if modes.is_empty():
		state.fire_mode = -1
		return
	if not modes.has(state.fire_mode):
		state.fire_mode = modes[0]


static func effective(wd: WeaponData, state: WeaponState) -> int:
	return AttachmentService.get_effective_fire_mode(wd, state)


static func display_name(wd: WeaponData, state: WeaponState) -> String:
	return AttachmentService.get_fire_mode_display_name(wd, state)


# B 键：在允许的模式里循环；返回是否真的切换了
static func toggle(wd: WeaponData, state: WeaponState) -> bool:
	if wd == null or state == null or wd.is_melee():
		return false
	if not wd.has_special_fire_mode:
		return false
	var modes := available_modes(wd)
	if modes.size() < 2:
		return false
	var index := modes.find(state.fire_mode)
	index = 0 if index < 0 else (index + 1) % modes.size()
	state.fire_mode = modes[index]
	return true


static func _add_unique(modes: Array[int], mode: int) -> void:
	if not modes.has(mode):
		modes.append(mode)
