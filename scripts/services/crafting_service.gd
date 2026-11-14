class_name CraftingService
extends RefCounted

# 制造/改枪需求的通用检查。当前不接 UI，供未来制造台/改枪台复用。
# - RecipeData 检查技能等级、配方是否学会、材料
# - 制造台 UI 只需要读这里的返回值

static func recipe_unlocked(profile: Profile, item: ItemData, skill_level: int) -> bool:
	if profile == null or item == null or item.craft_recipe == null:
		return false
	var recipe := item.craft_recipe
	if recipe.required_skill_id != "" and skill_level < recipe.required_skill_level:
		return false
	if recipe.requires_known_recipe and not profile.known_recipes.has(item.id):
		return false
	return true


static func missing_ingredients(profile: Profile, recipe: CraftRecipeData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null or recipe == null:
		return out
	for ing in recipe.ingredients:
		if ing == null or ing.item_id == "":
			continue
		var have := _count_item(profile, ing.item_id)
		if have < ing.count:
			out.append({"item_id": ing.item_id, "need": ing.count, "have": have})
	return out


static func can_craft(profile: Profile, item: ItemData, skill_level: int) -> bool:
	if not recipe_unlocked(profile, item, skill_level):
		return false
	return missing_ingredients(profile, item.craft_recipe).is_empty()


static func _count_item(profile: Profile, item_id: String) -> int:
	var total := 0
	for stack in profile.stash:
		if stack != null and stack.item != null and (stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id):
			total += stack.count
	for stack in profile.backpack:
		if stack != null and stack.item != null and (stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id):
			total += stack.count
	return total
