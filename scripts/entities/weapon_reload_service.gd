class_name WeaponReloadService
extends RefCounted

# 换弹/逐发装填的纯计算，不依赖场景节点。
# 倍率由 WeaponController 传入（黑肢/改装），方便单测。


static func total_time(wd: WeaponData, reload_mult: float = 1.0) -> float:
	if wd == null:
		return 0.05
	return maxf(wd.reload_time * reload_mult, 0.05)


static func stage_one_time(wd: WeaponData, reload_mult: float = 1.0) -> float:
	if wd == null:
		return 0.05
	var total := maxf(wd.reload_time * reload_mult, 0.1)
	return maxf(0.05, total * clampf(wd.reload_stage_split, 0.1, 0.9))


static func stage_two_time(wd: WeaponData, reload_mult: float = 1.0) -> float:
	return maxf(0.05, total_time(wd, reload_mult) - stage_one_time(wd, reload_mult))


# 弹匣 >= bulk_reload_below 时逐发装填；低于阈值则一次装多枚
static func should_load_per_round(wd: WeaponData, state: WeaponState, reload_amount: int) -> bool:
	if wd == null or state == null:
		return false
	if not wd.per_round_reload or reload_amount <= 1:
		return false
	var threshold := wd.bulk_reload_below
	if threshold <= 0:
		return true
	return state.magazine_ammo >= threshold


static func per_round_step_time(wd: WeaponData, reload_mult: float = 1.0) -> float:
	if wd == null:
		return 0.05
	return maxf(0.05, wd.per_round_load_time * reload_mult)
