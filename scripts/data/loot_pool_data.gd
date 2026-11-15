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
