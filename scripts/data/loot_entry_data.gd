extends Resource
class_name LootEntryData

# 掉落表里的一条：物品、权重、数量范围。
# 权重只是相对值；把同一条重复放两次等于加倍权重。

@export var item: ItemData
@export var weight: float = 1.0
@export var min_count: int = 1
@export var max_count: int = 1
