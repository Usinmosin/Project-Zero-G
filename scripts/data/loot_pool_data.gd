extends Resource
class_name LootPoolData

# 物资池：场景里的 LootSpawnPoint / LootContainer 引用不同 .tres 控制内容。
# 基础池权重/数量由 LootTableData 控制；这里额外控制贵重物品、总堆数和数量倍率。

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var loot_table: LootTableData
@export var valuable_table: LootTableData
@export_range(0.0, 1.0, 0.01) var valuable_chance: float = 0.05
@export_range(0.0, 5.0, 0.1) var count_multiplier: float = 1.0
@export var max_total_stacks: int = 6
@export var empty_chance: float = 0.0


# 场景实例覆盖：不修改共享 .tres，返回一个临时副本。
static func effective(
	base: LootPoolData,
	table_override: LootTableData = null,
	valuable_override: LootTableData = null,
	valuable_chance: float = -1.0,
	count_multiplier_value: float = -1.0,
	max_stacks: int = -1,
	empty_value: float = -1.0,
) -> LootPoolData:
	var p: LootPoolData = base.duplicate(true) as LootPoolData if base != null else LootPoolData.new()
	if table_override != null:
		p.loot_table = table_override
	if valuable_override != null:
		p.valuable_table = valuable_override
	if valuable_chance >= 0.0:
		p.valuable_chance = valuable_chance
	if count_multiplier_value >= 0.0:
		p.count_multiplier = count_multiplier_value
	if max_stacks >= 0:
		p.max_total_stacks = max_stacks
	if empty_value >= 0.0:
		p.empty_chance = empty_value
	return p
