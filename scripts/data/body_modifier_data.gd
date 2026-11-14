extends Resource
class_name BodyModifierData

# 身体变异 / 器官改造 / 未来义体。
# 不占头/身体/手/腿装备槽；由 Profile.body_modifications 记录已安装 id。
# HealthComponent.body_modifiers 会读取这些数据，叠加部位生命和伤害倍率。

enum Category {
	MUTATION = 0,   # 身体变异
	ORGAN = 1,      # 器官改造
	CYBERWARE = 2,  # 未来义体
}

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var category: Category = Category.MUTATION
@export var part_id: String = ""             # head/thorax/...；空 = 全部
@export var health_bonus: float = 0.0        # 该部位最大生命增加
@export var damage_multiplier: float = 1.0   # 该部位受到伤害倍率
@export var tags: Array[String] = []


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
