extends Resource
class_name CraftRecipeData

# 制造配方（未来制造台使用）。
# - requires_known_recipe = false：技能等级达到后自动学会
# - requires_known_recipe = true：必须已学会（Profile.known_recipes）
# - ingredients：材料 + 数量

@export var required_skill_id: String = ""
@export var required_skill_level: int = 1
@export var requires_known_recipe: bool = false
@export var ingredients: Array[CraftIngredientData] = []
@export_multiline var note: String = ""
