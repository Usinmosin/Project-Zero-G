extends Node
# class_name 让 Godot 全局认识 "Inventory" 这个词，其他脚本就能直接用这个类型
class_name Inventory
signal inventory_changed  # 背包内容改变时发出此信号
# ==================== 基础配置 ====================
# @export 表示这个变量可以在 Godot 编辑器的右侧属性面板（Inspector）里看到并修改
@export var max_volume: float = 20.0  # 背包最大能装多少体积
@export var max_weight: float = 30.0  # 背包最大能承受多少重量（千克）

# 容器的类型（枚举），用来区分是玩家的背包，还是地上的箱子
enum ContainerType {
	PLAYER_BACKPACK,  # 玩家背包：有体积限制，有重量限制
	SCENE_CONTAINER,  # 场景箱子：有体积限制，无重量限制
	CORPSE,           # 敌人尸体：有体积限制，无重量限制
	GROUND_DROP       # 地上掉落物：无体积限制，无重量限制
}
# 默认是玩家背包
@export var container_type: ContainerType = ContainerType.PLAYER_BACKPACK

# 用来存放物品的数组（列表）。里面装的是 ItemStack 物品堆叠对象
var items: Array[ItemStack] = []

func _ready() -> void:
	# 只有玩家自己的背包才从档案里加载
	if container_type == ContainerType.PLAYER_BACKPACK and GameState.profile != null:
		# 直接赋值（GameState._copy_stacks 会返回正确的类型）
		items = GameState._copy_stacks(GameState.profile.backpack, false)
		inventory_changed.emit()
		print("[背包] 已从存档加载物品，数量：", items.size())

# ==================== 查询接口 ====================

# 计算当前里面所有物品的总体积
func get_total_volume() -> float:
	var total := 0.0  # 初始体积为 0
	for stack in items:  # 遍历里面的每一个物品堆
		if stack and stack.item:  # 确保物品和物品数据不为空
			total += stack.item.volume * stack.count  # 体积 = 单个物品体积 × 数量
	return total

# 计算当前里面所有物品的总重量
func get_total_weight() -> float:
	var total := 0.0
	for stack in items:
		if stack and stack.item:
			total += stack.item.weight * stack.count  # 重量 = 单个物品重量 × 数量
	return total

# 判断能不能把指定物品加进来（返回 true 可以加，false 不行）
func can_add(item: ItemData, count: int = 1) -> bool:
	# 如果是掉在地上的物品，没有空间限制，直接放行
	if container_type == ContainerType.GROUND_DROP:
		return true
	
	# 检查容积限制：如果当前体积 + 准备放入的体积 > 最大体积，就不行
	var required_volume := item.volume * count
	if get_total_volume() + required_volume > max_volume:
		return false
	
	# 检查负重限制（只有玩家背包才受重量限制）
	if container_type == ContainerType.PLAYER_BACKPACK:
		var required_weight := item.weight * count
		if get_total_weight() + required_weight > max_weight:
			return false
			
	return true  # 都检查通过了，可以加


# ==================== 核心操作 ====================

# 真正把物品加进去的函数。返回 0 代表成功，返回 1 或其他数字代表失败（后续可扩展）
func add(item: ItemData, count: int = 1, weapon_state: WeaponState = null) -> int:
	if item == null or count <= 0:
		return 1
	# 先检查能不能加，不能加直接返回失败
	if not can_add(item, count):
		return 1
		
	# 如果物品可以堆叠（比如子弹，max_stack > 1）
	if item.max_stack > 1:
		# 先找背包里有没有同类的物品，可以叠在一起的
		for stack in items:
			if stack.item == item and stack.count < item.max_stack:
				# 计算这个堆叠还能塞几个
				var space: int = int(item.max_stack) - int(stack.count)
				# 看是包里剩下的空间大，还是我们准备加的数量多，取小的那个
				var to_add := mini(space, count)
				stack.count += to_add  # 叠加上去
				count -= to_add        # 剩下的数量
				if count <= 0:         # 如果全加完了，直接结束
					return 0
					
	# 剩下的数量（或者无法堆叠的物品），需要新建一个物品堆（ItemStack）
	while count > 0:
		var new_count := mini(item.max_stack, count)
		var stack := ItemStack.new()                 # 创建新的物品堆
		stack.item = item
		stack.count = new_count
		# 如果是武器，并且刚好是唯一的一把，把武器状态（比如弹匣里的子弹）传进去
		if weapon_state != null and count == new_count:
			stack.weapon_state = weapon_state
		items.append(stack)  # 放进背包列表
		count -= new_count
		inventory_changed.emit()  # <--- 新增这行：通知UI更新
	return 0  # 成功加完返回 0


# ==================== UI 显示辅助 ====================

# 容积占用比例（比如用了 10 体积，上限 20，就返回 0.5），用于UI进度条显示
func capacity_ratio() -> float:
	if max_volume <= 0: return 0.0
	return get_total_volume() / max_volume

# 负重占用比例（可能超过 1.0，表示超重了）
func weight_ratio() -> float:
	if max_weight <= 0: return 0.0
	return get_total_weight() / max_weight

# 判断是否超重（虽然放进去了，但走不动路，后续做惩罚逻辑用）
func is_overweight() -> bool:
	if container_type != ContainerType.PLAYER_BACKPACK:
		return false
	return get_total_weight() > max_weight

# 根据 ID 获取背包里的物品数据（用于换弹时提取子弹的伤害等参数）
func get_item_data_by_id(item_id: String) -> ItemData:
	for stack in items:
		if stack.item.id == item_id:
			return stack.item
	return null


# 按索引精确扣除（保留物品堆的 weapon_state，供 UI 转移使用）
# amount < 0 表示整堆取出
func remove_from_index(index: int, amount: int = -1) -> bool:
	if index < 0 or index >= items.size():
		return false
	var stack := items[index]
	var want := stack.count if amount < 0 else mini(amount, stack.count)
	if want <= 0:
		return false
	stack.count -= want
	if stack.count <= 0:
		items.remove_at(index)
	inventory_changed.emit()
	return true


# 从背包中扣除指定 ID 和数量的物品
func remove_item(item_id: String, count: int) -> bool:
	var remaining := count
	
	# 倒序遍历，因为删除数组元素时正序会导致索引错乱
	for i in range(items.size() - 1, -1, -1):
		var stack := items[i]
		if stack.item.id == item_id:
			var to_remove: int = mini(stack.count, remaining)
			stack.count -= to_remove
			remaining -= to_remove
			
			# 如果这组物品被扣光了，从背包里删掉
			if stack.count <= 0:
				items.remove_at(i)
				
			if remaining <= 0:
				inventory_changed.emit()
				return true # 全扣完了
				
	return false # 背包里的数量不够扣

# ==================== 整堆转移（保留容器内容/耐久/武器状态）====================
func can_add_stack(stack: ItemStack) -> bool:
	if stack == null or stack.item == null:
		return false
	if container_type == ContainerType.GROUND_DROP:
		return true
	if get_total_volume() + stack.item.volume * float(stack.count) > max_volume:
		return false
	if container_type == ContainerType.PLAYER_BACKPACK:
		if get_total_weight() + stack.item.weight * float(stack.count) > max_weight:
			return false
	return true


# 把一整堆（连同 contents / weapon_state / durability）放进背包
func add_stack(stack: ItemStack) -> int:
	if stack == null or stack.item == null or stack.count <= 0:
		return 1
	if not can_add_stack(stack):
		return 1
	# 容器/有状态的堆不合并，直接放进去，避免内容丢失
	if stack.is_container() or not stack.contents.is_empty() or stack.weapon_state != null or stack.durability >= 0.0:
		items.append(stack)
		inventory_changed.emit()
		return 0
	if stack.item.max_stack > 1:
		for existing in items:
			if existing.item == stack.item and existing.count < existing.item.max_stack and existing.contents.is_empty():
				var space: int = existing.item.max_stack - existing.count
				var moved: int = mini(space, stack.count)
				existing.count += moved
				stack.count -= moved
				if stack.count <= 0:
					inventory_changed.emit()
					return 0
	items.append(stack)
	inventory_changed.emit()
	return 0


# 取出某一整堆（保留内容），调用方负责把它放去别处
func take_stack_at(index: int) -> ItemStack:
	if index < 0 or index >= items.size():
		return null
	var stack := items[index]
	items.remove_at(index)
	inventory_changed.emit()
	return stack