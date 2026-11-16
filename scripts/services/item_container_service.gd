class_name ItemContainerService

# 穿戴容器的存取规则（CDDA 风格口袋）。
# 容器本体是一个 ItemStack（GearData.storage_volume > 0），
# 里面的东西存在 ItemStack.contents 里，丢弃容器时内容一起带走。


static func get_capacity(stack: ItemStack) -> float:
	var gear := stack.get_container_gear() if stack != null else null
	return gear.storage_volume if gear != null else 0.0


static func get_max_weight(stack: ItemStack) -> float:
	var gear := stack.get_container_gear() if stack != null else null
	return gear.storage_max_weight if gear != null else 0.0


static func can_store(stack: ItemStack, item: ItemData, count: int = 1) -> bool:
	if stack == null or item == null or count <= 0:
		return false
	var gear := stack.get_container_gear()
	if gear == null:
		return false
	if not gear.accepts_item(item):
		return false
	var capacity := gear.storage_volume
	if stack.get_contents_volume() + item.volume * float(count) > capacity + 0.0001:
		return false
	if gear.storage_max_weight > 0.0:
		if stack.get_contents_weight() + item.weight * float(count) > gear.storage_max_weight + 0.0001:
			return false
	return true


# 放入物品；成功返回 0
static func store(stack: ItemStack, item: ItemData, count: int = 1, weapon_state: WeaponState = null) -> int:
	if not can_store(stack, item, count):
		return 1

	var remaining := count
	# 先合并可堆叠
	if item.max_stack > 1:
		for existing in stack.contents:
			if existing == null or existing.item != item:
				continue
			if existing.count >= item.max_stack:
				continue
			var space: int = item.max_stack - existing.count
			var moved: int = mini(space, remaining)
			existing.count += moved
			remaining -= moved
			if remaining <= 0:
				return 0

	while remaining > 0:
		var take: int = mini(item.max_stack, remaining)
		var new_stack := ItemStack.new()
		new_stack.item = item
		new_stack.count = take
		if weapon_state != null and remaining == take:
			new_stack.weapon_state = weapon_state
		stack.contents.append(new_stack)
		remaining -= take
	return 0


# 取出第 index 个物品堆的一部分；返回取出的新堆（可能为空）
static func take_at(stack: ItemStack, index: int, count: int = -1) -> ItemStack:
	if stack == null or index < 0 or index >= stack.contents.size():
		return null
	var source := stack.contents[index]
	if source == null or source.item == null:
		return null
	var want: int = source.count if count <= 0 else mini(count, source.count)
	var taken := ItemStack.new()
	taken.item = source.item
	taken.count = want
	taken.weapon_state = source.weapon_state
	taken.durability = source.durability
	if want >= source.count:
		stack.contents.remove_at(index)
	else:
		source.count -= want
	return taken


# 把整个容器内容倒空（丢弃时不用，保留内容用）
static func empty(stack: ItemStack) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if stack == null:
		return out
	out.assign(stack.contents)
	stack.contents.clear()
	return out


static func describe(stack: ItemStack) -> String:
	if stack == null or not stack.is_container():
		return ""
	return "%.1f / %.1f" % [stack.get_contents_volume(), get_capacity(stack)]
