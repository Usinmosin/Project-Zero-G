class_name WeaponTierService
extends RefCounted

# 自制武器（铁管系列）的等级：只有 tier >= 1 的武器吃这套系数。
# 制式武器 tier = 0，所有系数都是 1.0，不受影响。
# 等级只放大「武器本体的差距」：耐久上限、散布、卡壳；不直接改伤害。

const MAX_TIER := 4

# index = tier（0 未分级 / 1 T1 / 2 T2 / 3 T3 / 4 T4）
const DURABILITY_MULT := [1.0, 0.7, 1.0, 1.3, 1.6]
const SPREAD_MULT := [1.0, 1.25, 1.0, 0.85, 0.75]
const JAM_MULT := [1.0, 1.5, 1.0, 0.7, 0.5]
const TIER_NAMES := ["标准", "T1 民用", "T2 工业", "T3 军用", "T4 实验"]


static func clamp_tier(tier: int) -> int:
	return clampi(tier, 0, MAX_TIER)


static func tier_name(tier: int) -> String:
	return TIER_NAMES[clamp_tier(tier)]


static func durability_mult(tier: int) -> float:
	return DURABILITY_MULT[clamp_tier(tier)]


static func spread_mult(tier: int) -> float:
	return SPREAD_MULT[clamp_tier(tier)]


static func jam_mult(tier: int) -> float:
	return JAM_MULT[clamp_tier(tier)]


# 原装枪管上限 × 等级系数
static func max_barrel(data: WeaponData, state: WeaponState) -> float:
	if data == null:
		return 0.0
	var tier := state.tier if state != null else 0
	return maxf(data.max_durability * durability_mult(tier), 1.0)


static func max_action(data: WeaponData, state: WeaponState) -> float:
	if data == null:
		return 0.0
	var tier := state.tier if state != null else 0
	return maxf(data.action_max_durability * durability_mult(tier), 1.0)


# 能不能升级（只对铁管系列开放，由调用方检查 series）
static func can_upgrade(state: WeaponState) -> bool:
	return state != null and state.tier >= 1 and state.tier < MAX_TIER


static func apply_to_new_state(state: WeaponState, data: WeaponData) -> void:
	if state == null or data == null:
		return
	var tier := clamp_tier(state.tier)
	if tier <= 0:
		return
	state.current_durability = max_barrel(data, state)
	if data.action_durability_enabled():
		state.action_durability = max_action(data, state)
