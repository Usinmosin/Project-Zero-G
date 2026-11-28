extends Resource
class_name SkillData

@export var id: String = ""              # 技能的唯一 ID，比如 "looting", "shooting"
@export var display_name: String = ""    # 技能名称
@export var max_level: int = 10          # 满级
@export var base_exp: float = 100.0      # 1 级升 2 级的基础经验
@export var exp_multiplier: float = 1.5  # 每级经验递增倍率

@export_group("效果")
@export var category: StringName = &"combat"          # combat / survival / crafting / medical
@export var effect_profile: SkillEffectProfile         # 属性曲线；空 = 暂无数值效果
@export var stat_weights: Dictionary = {}              # 该技能对各属性的权重
@export_multiline var description: String = ""
