extends Resource
class_name BodyModifierData

# 未来身体变异 / 器官 / 义体的生命修正接口。
# 不占头/身体/手/腿装备槽；由未来的义体/器官系统收集后塞进 HealthComponent.body_modifiers。

@export var id: String = ""
@export var display_name: String = ""
@export var part_id: String = ""             # head/thorax/...；空 = 全部
@export var health_bonus: float = 0.0        # 该部位最大生命增加
@export var damage_multiplier: float = 1.0   # 该部位受到伤害倍率
@export var tags: Array[String] = []
