extends ItemData
class_name BodyModifierData

# 身体变异 / 器官改造 / 未来义体。
# 本身是物品（可进仓库/商人/掉落），安装后记录到 Profile.body_modifications。
# 不占头/身体/手/腿装备槽；由 HealthComponent.body_modifiers 应用生命修正。
# 安装规则：
#   - 必须在指定终端（默认 medical_terminal）
#   - required_skill_id 达到 required_skill_level
#   - 消耗 1 个自身物品 + required_items
# 未来制造：ItemData.craft_recipe 可挂 CraftRecipeData。

enum Category {
	MUTATION = 0,   # 身体变异
	ORGAN = 1,      # 器官改造
	CYBERWARE = 2,  # 未来义体
}

enum LimbType {
	BIOLOGICAL = 0,
	MECHANICAL = 1,
}

@export var category: Category = Category.MUTATION
@export var part_id: String = ""             # head/thorax/...；空 = 全部
@export var health_bonus: float = 0.0        # 该部位最大生命增加
@export var damage_multiplier: float = 1.0   # 该部位受到伤害倍率
@export var tags: Array[String] = []
@export var install_risk: float = 0.0        # 基础安装失败率（受难度倍率影响）
@export var status_resistance: Dictionary = {} # {"bleed": 0.5, "burn": 0.2, ...}

@export_group("仿生模块（CBM）")
@export var is_bionic: bool = false
@export var max_install: int = 1              # 可安装次数；-1 = 无限（储电类）
@export var power_capacity_kj: float = 0.0    # 电力储存类：+容量
@export var passive_drain_w: float = 0.0      # 常开耗电（W）
@export var spread_multiplier: float = 1.0    # 目标锁定
@export var recoil_multiplier: float = 1.0
@export var move_speed_multiplier: float = 1.0 # 关节伺服
@export var melee_damage_multiplier: float = 1.0
@export var active_ability_id: String = ""    # 主动技能 id（adrenaline / ...）
@export var active_power_cost_kj: float = 0.0
@export var active_cooldown_s: float = 0.0
@export var active_duration_s: float = 0.0
@export var active_hotkey: int = 0            # 1~9，V 列表里用
@export var install_anesthetic: bool = true   # 安装要消耗 1 份麻醉剂
@export_group("肢体替换")
@export var replace_limb: bool = false       # true：把 part_id 替换成义体/移植肢体
@export var limb_type: LimbType = LimbType.BIOLOGICAL
@export var limb_speed_multiplier: float = 1.0
@export var limb_jump_multiplier: float = 1.0

@export_group("术后恢复")
@export var post_op_effect_id: String = "post_op_weakness"
@export var post_op_turns: int = 1
@export var post_op_magnitude: float = 1.0

@export_group("安装限制")
@export var requires_medical_terminal: bool = true  # true：必须基地医疗终端；false：允许未来战地安装
@export var install_station: String = "medical_terminal"  # 兼容旧字段
@export var required_skill_id: String = "medical"
@export var required_skill_level: int = 1
@export var required_items: Array[CraftIngredientData] = []


func _init() -> void:
	item_type = ItemType.BODY_MOD


func resistance_for(effect_id: String) -> float:
	return clampf(float(status_resistance.get(effect_id, 0.0)), 0.0, 1.0)


func category_name() -> String:	match category:
		Category.ORGAN:
			return "器官改造"
		Category.CYBERWARE:
			return "义体"
		_:
			return "身体变异"


func effect_text() -> String:
	var lines: PackedStringArray = []
	if health_bonus != 0.0:
		lines.append("部位生命 %+.0f" % health_bonus)
	if not is_equal_approx(damage_multiplier, 1.0):
		lines.append("受伤倍率 %.2f" % damage_multiplier)
	if part_id != "":
		lines.append("部位：%s" % part_id)
	if replace_limb:
		lines.append("替换为%s肢体" % ("机械" if limb_type == LimbType.MECHANICAL else "生物"))
	if install_risk > 0.0:
		lines.append("安装风险 %.0f%%" % (install_risk * 100.0))
	if post_op_turns > 0:
		lines.append("术后虚弱 %d 回合" % post_op_turns)
	if is_bionic:
		if power_capacity_kj > 0.0:
			lines.append("电力容量 +%.0f kJ" % power_capacity_kj)
		if passive_drain_w > 0.0:
			lines.append("常开耗电 %.0f W" % passive_drain_w)
		if not is_equal_approx(spread_multiplier, 1.0):
			lines.append("散布 ×%.2f" % spread_multiplier)
		if not is_equal_approx(recoil_multiplier, 1.0):
			lines.append("后坐 ×%.2f" % recoil_multiplier)
		if not is_equal_approx(move_speed_multiplier, 1.0):
			lines.append("移速 ×%.2f" % move_speed_multiplier)
		if not is_equal_approx(melee_damage_multiplier, 1.0):
			lines.append("近战 ×%.2f" % melee_damage_multiplier)
		if active_ability_id != "":
			lines.append("主动：%s（%.0f kJ / 冷却 %.0fs / 持续 %.0fs）" % [active_ability_id, active_power_cost_kj, active_cooldown_s, active_duration_s])
	if lines.is_empty():
		lines.append("无直接生命修正")
	return " · ".join(lines)
