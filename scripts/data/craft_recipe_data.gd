extends Resource
class_name CraftRecipeData

# 制造配方（未来制造台使用）。
# - requires_known_recipe = false：技能等级达到后自动学会
# - requires_known_recipe = true：必须已学会（Profile.known_recipes）
# - ingredients：材料 + 数量

@export var required_skill_id: String = ""
@export var required_skill_level: int = 1
@export var required_crafting_level: int = 1   # 制造技能最低等级；和主技能取更严格的一项
@export var requires_known_recipe: bool = false
@export var ingredients: Array[CraftIngredientData] = []
@export var station_tier: int = 1
@export var required_qualities: Array[String] = []  # ["cutting:1"]
@export var craft_time: float = 0.0        # 已弃用：制造改为即时完成
@export var batch_max: int = 1            # 已弃用：一次一件，不做批量
@export var output_count: int = 1
@export var output_tier: int = 0   # 产出物品的武器等级（铁管枪 T1 = 1）
@export var base_success_chance: float = 1.0   # 达到最低等级时的成功率；1.0 = 稳定成功
@export_range(0.0, 1.0, 0.01) var success_chance_per_level: float = 0.1  # 每高一级增加的成功率
@export var disassemble_yield: Array[CraftIngredientData] = []
@export_multiline var note: String = ""
@export var variant_name: String = ""
@export_multiline var variant_note: String = ""
