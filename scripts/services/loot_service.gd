class_name LootService
extends RefCounted

# ==================== 掉落表结算 ====================
# 纯静态服务，不依赖场景树，方便敌人、箱子、任务奖励共用。
# 规则：
#   1. guaranteed 里的条目每次必掉
#   2. 再按 min_rolls ~ max_rolls 抽若干次，按 weight 加权
#   3. 数量在 min_count ~ max_count 之间随机
#   4. 可堆叠物品会自动合并；武器会生成满弹匣的 WeaponState

static func roll(table: LootTableData) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if table == null:
		return out

	for entry in table.guaranteed:
		_append_entry(out, entry)

	var min_rolls: int = maxi(table.min_rolls, 0)
	var max_rolls: int = maxi(table.max_rolls, min_rolls)
	var rolls := randi_range(min_rolls, max_rolls)
	var mult := 1.0
	if GameState.profile != null:
		mult = GameState.profile.get_difficulty().loot_multiplier
	rolls = maxi(roundi(float(rolls) * mult), 0)
	for i in range(rolls):
		var entry := _pick_weighted(table.entries)
		if entry != null:
			_append_entry(out, entry)

	return out


# 按 LootPoolData 结算：基础池 + 贵重物品 + 数量倍率/总堆数上限
static func roll_pool(pool: LootPoolData) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if pool == null or pool.loot_table == null:
		return out
	if randf() < clampf(pool.empty_chance, 0.0, 1.0):
		return out
	for stack in roll(pool.loot_table):
		stack.count = maxi(roundi(float(stack.count) * maxf(pool.count_multiplier, 0.0)), 1)
		out.append(stack)
	if pool.valuable_table != null and randf() < clampf(pool.valuable_chance, 0.0, 1.0):
		for stack in roll(pool.valuable_table):
			stack.count = maxi(roundi(float(stack.count) * maxf(pool.count_multiplier, 0.0)), 1)
			out.append(stack)
	if pool.max_total_stacks > 0 and out.size() > pool.max_total_stacks:
		out.resize(pool.max_total_stacks)
	return out


static func _pick_weighted(entries: Array) -> LootEntryData:
	var total := 0.0
	for entry in entries:
		if entry is LootEntryData and entry.item != null and entry.weight > 0.0:
			total += entry.weight
	if total <= 0.0:
		return null

	var roll := randf() * total
	for entry in entries:
		if not (entry is LootEntryData) or entry.item == null or entry.weight <= 0.0:
			continue
		roll -= entry.weight
		if roll <= 0.0:
			return entry
	return null


static func _append_entry(out: Array[ItemStack], entry: LootEntryData) -> void:
	if entry == null or entry.item == null:
		return

	var min_count: int = maxi(entry.min_count, 1)
	var max_count: int = maxi(entry.max_count, min_count)
	var count := randi_range(min_count, max_count)

	var stack := ItemStack.new()
	stack.item = entry.item
	stack.count = count

	var weapon := entry.item as WeaponData
	if weapon != null:
		# 武器不叠加：掉一把满弹匣的
		stack.count = 1
		stack.weapon_state = WeaponState.new()
		stack.weapon_state.magazine_ammo = weapon.max_ammo
		stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(weapon.caliber)
		stack.weapon_state.current_durability = weapon.max_durability
		out.append(stack)
		return

	_merge_stack(out, stack)


static func _merge_stack(out: Array[ItemStack], stack: ItemStack) -> void:
	if stack.item == null:
		return

	if stack.item.max_stack > 1:
		for existing in out:
			if existing.item == stack.item and existing.count < existing.item.max_stack:
				var space: int = existing.item.max_stack - existing.count
				var moved: int = mini(space, stack.count)
				existing.count += moved
				stack.count -= moved
				if stack.count <= 0:
					return

	out.append(stack)
