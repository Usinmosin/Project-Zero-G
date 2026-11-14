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

@export var category: Category = Category.MUTATION
@export var part_id: String = ""             # head/thorax/...；空 = 全部
@export var health_bonus: float = 0.0        # 该部位最大生命增加
@export var damage_multiplier: float = 1.0   # 该部位受到伤害倍率
@export var tags: Array[String] = []

@export_group("安装限制")
@export var requires_medical_terminal: bool = true  # true：必须基地医疗终端；false：允许未来战地安装
@export var install_station: String = "medical_terminal"  # 兼容旧字段
@export var required_skill_id: String = "medical"
@export var required_skill_level: int = 1
@export var required_items: Array[CraftIngredientData] = []


func _init() -> void:
	item_type = ItemType.BODY_MOD


func category_name() -> String:
	match category:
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
	if lines.is_empty():
		lines.append("无直接生命修正")
	return " · ".join(lines)
