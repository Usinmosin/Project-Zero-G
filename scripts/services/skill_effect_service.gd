class_name SkillEffectService
extends RefCounted

# 技能 → 数值。纯计算，不依赖 UI。
# 10 级、Lv4 基线；基础标签权重 1.0，改装标签 0.5；多技能加权叠加。

const MAX_LEVEL := 10
const BASELINE_LEVEL := 4
const BASE_TAG_WEIGHT := 1.0
const MOD_TAG_WEIGHT := 0.5
const SHOOTING_WEIGHT := 0.25

const STAT_IDS := [
	"recoil", "spread", "sway", "ads_speed", "reload_speed", "durability",
	"melee_damage", "melee_speed", "melee_stamina",
]

# [min, max]：小了是惩罚，大了会叠爆。
const STAT_LIMITS := {
	"recoil": [0.75, 1.25],
	"spread": [0.75, 1.25],
	"sway": [0.75, 1.25],
	"durability": [0.75, 1.25],
	"ads_speed": [0.85, 1.20],
	"reload_speed": [0.85, 1.20],
	"melee_damage": [0.75, 1.30],
	"melee_speed": [0.75, 1.25],
	"melee_stamina": [0.75, 1.30],
}


static func rank_name(level: int) -> String:
	if level <= 1:
		return "生疏"
	if level <= 3:
		return "入门"
	if level <= 6:
		return "熟练"
	return "大师"


static func resolve_provider(source) -> Object:
	if source == null:
		return GameState.profile
	if source is SkillSystem or source is Profile:
		return source
	if source is Node:
		var system: Node = source.get_node_or_null("SkillSystem")
		if system != null:
			return system
		if source.has_method("get_skill_level"):
			return source
	return GameState.profile


static func get_level(provider, skill_id: String) -> int:
	if provider == null:
		return 1
	if provider is SkillSystem:
		return clampi(int(provider.get_skill_level(skill_id)), 1, MAX_LEVEL)
	if provider is Profile:
		var entry = provider.skills.get(skill_id, {})
		if typeof(entry) == TYPE_DICTIONARY:
			return clampi(int(entry.get("level", 1)), 1, MAX_LEVEL)
		return 1
	if provider.has_method("get_skill_level"):
		return clampi(int(provider.get_skill_level(skill_id)), 1, MAX_LEVEL)
	return 1


static func skill_values(skill_id: String, level: int) -> Dictionary:
	var data := ContentRegistry.get_skill(skill_id)
	if data == null or data.effect_profile == null:
		return {}
	return data.effect_profile.values_at(level)


static func weapon_modifiers(data: WeaponData, state: WeaponState, source) -> Dictionary:
	var totals := {}
	for stat in STAT_IDS:
		totals[stat] = 1.0
	var breakdown: Array = []
	if data == null:
		return {"totals": totals, "breakdown": breakdown}

	var provider = resolve_provider(source)
	var tag_weights := AttachmentService.get_effective_tag_weights(data, state)
	for tag in tag_weights:
		var skill := ContentRegistry.get_skill(str(tag))
		if skill == null or skill.effect_profile == null:
			continue
		var level := get_level(provider, str(tag))
		var weight := float(tag_weights[tag])
		var effects := _accumulate(totals, skill, level, weight)
		breakdown.append({
			"skill_id": str(tag),
			"name": skill.display_name,
			"level": level,
			"weight": weight,
			"effects": effects,
		})

	# 全局射击：小权重，只补一点点通用掌握。
	if not data.is_melee():
		var shooting := ContentRegistry.get_skill("shooting")
		if shooting != null and shooting.effect_profile != null:
			var shooting_level := get_level(provider, "shooting")
			var shooting_effects := _accumulate(totals, shooting, shooting_level, SHOOTING_WEIGHT)
			breakdown.append({
				"skill_id": "shooting",
				"name": shooting.display_name,
				"level": shooting_level,
				"weight": SHOOTING_WEIGHT,
				"effects": shooting_effects,
			})

		# 换弹是独立全局技能；武器标签只保留少量换弹权重。
		var reloading := ContentRegistry.get_skill("reloading")
		if reloading != null and reloading.effect_profile != null:
			var reload_level := get_level(provider, "reloading")
			var reload_effects := _accumulate(totals, reloading, reload_level, 1.0)
			breakdown.append({
				"skill_id": "reloading",
				"name": reloading.display_name,
				"level": reload_level,
				"weight": 1.0,
				"effects": reload_effects,
			})

	for stat in totals:
		totals[stat] = _clamp_stat(stat, float(totals[stat]))
	return {"totals": totals, "breakdown": breakdown}


static func weapon_multiplier(data: WeaponData, state: WeaponState, source, stat: String) -> float:
	var modifiers := weapon_modifiers(data, state, source)
	return float(modifiers.get("totals", {}).get(stat, 1.0))


static func _accumulate(totals: Dictionary, skill: SkillData, level: int, tag_weight: float) -> Dictionary:
	var effects := {}
	if skill.effect_profile == null:
		return effects
	var profile: SkillEffectProfile = skill.effect_profile
	for stat in stats_for(skill):
		var curve := profile.get_curve(stat)
		if curve.is_empty():
			continue
		var skill_weight := float(skill.stat_weights.get(stat, 1.0))
		if is_zero_approx(skill_weight):
			continue
		var delta := (profile.value_at(stat, level) - 1.0) * tag_weight * skill_weight
		totals[stat] = float(totals.get(stat, 1.0)) + delta
		effects[stat] = 1.0 + delta
	return effects


static func stats_for(skill: SkillData) -> Array:
	if skill.effect_profile == null:
		return []
	var out: Array = []
	for curve in skill.effect_profile.curves:
		var stat := str(curve.get("stat_id", ""))
		if stat != "" and not out.has(stat):
			out.append(stat)
	return out


static func _clamp_stat(stat: String, value: float) -> float:
	var limits = STAT_LIMITS.get(stat, [0.5, 1.5])
	return clampf(value, float(limits[0]), float(limits[1]))
