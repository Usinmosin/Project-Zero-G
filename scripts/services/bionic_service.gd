class_name BionicService
extends RefCounted

# 仿生模块（CBM）的安装规则与电力计算。
# 不按身体部位占位：所有 CBM 共用一个「无限插槽」，
# 由每件 CBM 的 max_install 决定能否重复安装（储电类可多装，主动技能类只能 1 件）。

const BASE_CAPACITY_KJ := 50.0


static func installed_ids(profile: Profile) -> Array[String]:
	var out: Array[String] = []
	if profile != null:
		out.assign(profile.body_modifications)
	return out


static func installed_count(profile: Profile, mod_id: String) -> int:
	var count := 0
	if profile == null:
		return 0
	for id in profile.body_modifications:
		if id == mod_id:
			count += 1
	return count


static func can_install(profile: Profile, mod: BodyModifierData) -> bool:
	if profile == null or mod == null:
		return false
	var limit := mod.max_install
	if limit < 0:
		return true
	return installed_count(profile, mod.id) < limit


static func capacity_kj(profile: Profile) -> float:
	var capacity := BASE_CAPACITY_KJ
	if profile == null:
		return capacity
	for id in profile.body_modifications:
		var mod := ContentRegistry.get_body_mod(id)
		if mod != null:
			capacity += maxf(mod.power_capacity_kj, 0.0)
	return capacity


static func power_kj(profile: Profile) -> float:
	if profile == null:
		return 0.0
	return clampf(profile.bionic_power_kj, 0.0, capacity_kj(profile))


static func set_power_kj(profile: Profile, value: float) -> void:
	if profile == null:
		return
	profile.bionic_power_kj = clampf(value, 0.0, capacity_kj(profile))


static func active_mods(profile: Profile) -> Array[BodyModifierData]:
	var out: Array[BodyModifierData] = []
	if profile == null:
		return out
	for id in profile.body_modifications:
		var mod := ContentRegistry.get_body_mod(id)
		if mod != null and mod.is_bionic and mod.active_ability_id != "" and not out.has(mod):
			out.append(mod)
	return out


static func passive_mods(profile: Profile) -> Array[BodyModifierData]:
	var out: Array[BodyModifierData] = []
	if profile == null:
		return out
	for id in profile.body_modifications:
		var mod := ContentRegistry.get_body_mod(id)
		if mod != null and mod.is_bionic:
			out.append(mod)
	return out


static func charge_cost(profile: Profile) -> int:
	if profile == null:
		return 0
	var missing := capacity_kj(profile) - power_kj(profile)
	return int(ceil(missing * 2.0))