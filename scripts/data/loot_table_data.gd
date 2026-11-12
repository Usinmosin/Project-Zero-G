extends Resource
class_name LootTableData

# 掉落表（静态数据）：随机抽 min_rolls~max_rolls 条，按权重选，再随机数量。
# 敌人 / 容器 / 撤离奖励都可以复用 LootService.roll(table)。

@export var id: String = ""
@export var min_rolls: int = 1
@export var max_rolls: int = 2
@export var entries: Array[LootEntryData] = []
@export var guaranteed: Array[LootEntryData] = []   # 必掉条目，每次都会结算
