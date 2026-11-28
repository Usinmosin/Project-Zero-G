class_name CraftingService
extends RefCounted

# 制造/改枪需求的通用检查。当前不接 UI，供未来制造台/改枪台复用。
# - RecipeData 检查技能等级、配方是否学会、材料
# - 制造台 UI 只需要读这里的返回值

static func recipe_unlocked(profile: Profile, item: ItemData, skill_level: int = -1, crafting_level: int = -1, recipe_override: CraftRecipeData = null) -> bool:
	if profile == null or item == null:
		return false
	var recipe := recipe_override if recipe_override != null else item.craft_recipe
	if recipe == null:
		return false
	var primary := _primary_level(profile, recipe, skill_level)
	if recipe.required_skill_id != "" and primary < recipe.required_skill_level:
		return false
	var craft := _crafting_level(profile, crafting_level)
	if recipe.required_crafting_level > 0 and craft < recipe.required_crafting_level:
		return false
	if recipe.requires_known_recipe and not profile.known_recipes.has(item.id):
		return false
	return true


# 主技能等级：武器标签 / 医疗等；没有主技能时视为不受限
static func _primary_level(profile: Profile, recipe: CraftRecipeData, override: int) -> int:
	if recipe == null or recipe.required_skill_id == "":
		return 99
	if override >= 0:
		return override
	return _skill_level(profile, recipe.required_skill_id)


static func _crafting_level(profile: Profile, override: int) -> int:
	if override >= 0:
		return override
	return _skill_level(profile, "crafting")


static func _skill_level(profile: Profile, skill_id: String) -> int:
	if profile == null or skill_id == "":
		return 1
	var entry = profile.skills.get(skill_id, {})
	if typeof(entry) == TYPE_DICTIONARY:
		return int(entry.get("level", 1))
	return 1


# 达到最低等级后的成功率；低于门槛返回 0，1.0 = 必然成功
static func get_success_chance(profile: Profile, item: ItemData, skill_level: int = -1, crafting_level: int = -1, recipe_override: CraftRecipeData = null) -> float:
	if profile == null or item == null:
		return 0.0
	var recipe := recipe_override if recipe_override != null else item.craft_recipe
	if recipe == null:
		return 0.0
	var required_primary := recipe.required_skill_level if recipe.required_skill_id != "" else 0
	var required_craft := recipe.required_crafting_level
	var min_level := maxi(required_primary, required_craft)
	var effective_level := 99
	if recipe.required_skill_id != "":
		effective_level = mini(effective_level, _primary_level(profile, recipe, skill_level))
	if required_craft > 0:
		effective_level = mini(effective_level, _crafting_level(profile, crafting_level))
	if effective_level < min_level:
		return 0.0
	if recipe.base_success_chance >= 1.0 or min_level <= 0:
		return 1.0
	var chance := recipe.base_success_chance + float(effective_level - min_level) * recipe.success_chance_per_level
	return clampf(chance, 0.0, 1.0)


# 基地没有 SkillSystem 节点，制造技能经验直接写进 Profile；下次进 Raid 时 SkillSystem 会恢复
static func grant_skill_exp(profile: Profile, skill_id: String, amount: float) -> void:
	if profile == null or skill_id == "" or amount <= 0.0:
		return
	var data := ContentRegistry.get_skill(skill_id)
	if data == null:
		return
	var entry = profile.skills.get(skill_id, {})
	var level := 1
	var exp := 0.0
	if typeof(entry) == TYPE_DICTIONARY:
		level = clampi(int(entry.get("level", 1)), 1, data.max_level)
		exp = maxf(float(entry.get("exp", 0.0)), 0.0)
	exp += amount
	while level < data.max_level:
		var required := data.base_exp * pow(data.exp_multiplier, level - 1)
		if exp < required:
			break
		exp -= required
		level += 1
	profile.skills[skill_id] = {"level": level, "exp": exp}


static func roll_success(chance: float) -> bool:
	if chance >= 1.0:
		return true
	if chance <= 0.0:
		return false
	return randf() < chance


static func missing_ingredients(profile: Profile, recipe: CraftRecipeData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null or recipe == null:
		return out
	for ing in recipe.ingredients:
		if ing == null:
			continue
		if ing.is_group():
			var group_have := count_available(profile, ing)
			if group_have < ing.group_count:
				out.append({
					"item_id": "", "options": ing.option_ids(),
					"group": ing.material_group.display_name if ing.material_group != null else "",
					"need": ing.group_count, "have": group_have,
				})
			continue
		var ids := ing.option_ids()
		if ids.is_empty():
			continue
		var have := count_available(profile, ing)
		if have < ing.count:
			out.append({"item_id": ing.item_id, "options": ids, "need": ing.count, "have": have})
	return out


# 一件材料需求（含替代项）当前拥有的总数
static func count_available(profile: Profile, ing: CraftIngredientData) -> int:
	if profile == null or ing == null:
		return 0
	if ing.is_group():
		return available_group_groups(profile, ing.material_group)
	var total := 0
	for option_id in ing.option_ids():
		total += _count_item(profile, option_id)
	return total


# 一组材料最多能满足多少组；不同成员按各自数量折算，混着用。
static func available_group_groups(profile: Profile, group: MaterialGroupData) -> int:
	if profile == null or group == null:
		return 0
	var total := 0
	for member_id in group.member_ids():
		total += _count_item(profile, member_id) / group.cost_for(member_id)
	return total


static func consume_group(profile: Profile, group: MaterialGroupData, count: int) -> bool:
	if profile == null or group == null or count <= 0:
		return false
	if available_group_groups(profile, group) < count:
		return false
	var remaining := count
	var members := group.member_ids()
	members.sort_custom(func(a: String, b: String) -> bool:
		return _material_priority(a) < _material_priority(b)
	)
	for member_id in members:
		var cost := group.cost_for(member_id)
		var can_take := _count_item(profile, member_id) / cost
		var take := mini(can_take, remaining)
		if take > 0:
			_consume_item(profile, member_id, take * cost)
			remaining -= take
		if remaining <= 0:
			return true
	return remaining <= 0


static func recipe_variants(item: ItemData) -> Array[CraftRecipeData]:
	var out: Array[CraftRecipeData] = []
	if item == null:
		return out
	if item.craft_recipe != null:
		out.append(item.craft_recipe)
	for recipe in item.craft_recipes:
		if recipe != null and not out.has(recipe):
			out.append(recipe)
	return out


static func can_craft(profile: Profile, item: ItemData, skill_level: int = -1, crafting_level: int = -1, recipe_override: CraftRecipeData = null) -> bool:
	if not recipe_unlocked(profile, item, skill_level, crafting_level, recipe_override):
		return false
	var recipe := recipe_override if recipe_override != null else item.craft_recipe
	return missing_ingredients(profile, recipe).is_empty()


static func get_tool(profile: Profile, tool_type: String = "crafting") -> ToolData:
	var station_id := "medical" if tool_type == "medical" else "workbench"
	var tools := StationToolService.tools(profile, station_id)
	return tools[0] if not tools.is_empty() else null


static func tool_qualities(profile: Profile, tool_type: String = "crafting") -> Dictionary:
	var station_id := "medical" if tool_type == "medical" else "workbench"
	return StationToolService.qualities(profile, station_id)


static func has_qualities(profile: Profile, required: Array[String], tool_type: String = "crafting") -> bool:
	var qualities := tool_qualities(profile, tool_type)
	for req in required:
		var parts := req.split(":")
		if parts.size() != 2:
			continue
		if int(qualities.get(parts[0], 0)) < int(parts[1]):
			return false
	return true


static func station_ok(profile: Profile, recipe: CraftRecipeData) -> bool:
	if profile == null or recipe == null:
		return false
	return profile.workbench_tier >= recipe.station_tier


static func _material_priority(item_id: String) -> int:
	var data := ContentRegistry.get_item(item_id)
	if data == null:
		return 9999
	var form_bonus := 0
	if data.material_form == &"scrap":
		form_bonus = -100
	return form_bonus + int(data.material_tier) * 1000 + int(data.base_value)


static func _consume_item(profile: Profile, item_id: String, count: int) -> int:
	if profile == null or item_id == "" or count <= 0:
		return 0
	var remaining := count
	for list in [profile.stash, profile.backpack]:
		var i := 0
		while i < list.size() and remaining > 0:
			var stack: ItemStack = list[i]
			if stack == null or stack.item == null or stack.item.id != item_id:
				i += 1
				continue
			var take := mini(stack.count, remaining)
			stack.count -= take
			remaining -= take
			if stack.count <= 0:
				list.remove_at(i)
				continue
			i += 1
	return count - remaining


static func _count_item(profile: Profile, item_id: String) -> int:
	var total := 0
	for stack in profile.stash:
		if stack != null and stack.item != null and (stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id):
			total += stack.count
	for stack in profile.backpack:
		if stack != null and stack.item != null and (stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id):
			total += stack.count
	return total
