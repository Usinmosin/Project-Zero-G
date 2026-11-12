extends Resource
class_name NpcShopEntryData

# 一个 NPC 货架条目（静态数据）。
# 解锁条件：好感度 + 可选的地图解锁；价格倍率按条目单独调。

@export var item: ItemData
@export var price_multiplier: float = 1.0
@export var min_affinity: int = 0
@export var required_map_id: String = ""     # 必须已解锁的地图 id（空=不限制）
@export var unlock_hint: String = ""         # 锁定时的自定义提示，空=自动生成
