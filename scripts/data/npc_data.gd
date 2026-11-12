extends Resource
class_name NpcData

# NPC 静态数据：名字、立绘、好感度参数、货架、收购偏好。
# 新增 NPC = 在 data/npcs 新建一个 .tres，不需要改 UI 代码。

@export var id: String = ""
@export var order: int = 0                    # 商人列表排序，小的在前
@export var display_name: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var portrait: Texture2D              # 先留空，等美术资源替换
@export var accent_color: Color = Color(0.55, 0.7, 0.9, 1)

@export_group("货架")
@export var shop_entries: Array[NpcShopEntryData] = []
@export var buy_ratio: float = 1.5           # 卖给玩家：base_value × buy_ratio
@export var sell_ratio: float = 0.7          # 从玩家收购：base_value × sell_ratio
@export var buy_types: Array[int] = []       # 收购哪些 ItemType（空=什么都收）

@export_group("好感度")
@export var max_affinity: int = 10
@export var affinity_per_trade: int = 1      # 每次买卖
@export var affinity_per_extraction: int = 1 # 每次成功撤离


func can_buy_entry(entry: NpcShopEntryData, profile: Profile) -> bool:
	if entry == null or entry.item == null:
		return false
	if affinity(profile) < entry.min_affinity:
		return false
	if entry.required_map_id != "" and not profile.unlocked_maps.has(entry.required_map_id):
		return false
	return true


func unlock_reason(entry: NpcShopEntryData, profile: Profile) -> String:
	if entry == null:
		return ""
	if affinity(profile) < entry.min_affinity:
		if entry.unlock_hint != "":
			return entry.unlock_hint
		return "需要好感度 %d" % entry.min_affinity
	if entry.required_map_id != "" and not profile.unlocked_maps.has(entry.required_map_id):
		if entry.unlock_hint != "":
			return entry.unlock_hint
		return "需要解锁地图 %s" % entry.required_map_id
	return ""


func affinity(profile: Profile) -> int:
	if profile == null:
		return 0
	return int(profile.npc_affinity.get(id, 0))


func buy_price(item: ItemData, entry: NpcShopEntryData = null) -> int:
	if item == null:
		return 0
	var multiplier := entry.price_multiplier if entry != null else 1.0
	return maxi(5, int(ceil(item.base_value * buy_ratio * multiplier)))


func sell_price(item: ItemData) -> int:
	if item == null:
		return 0
	return maxi(1, int(floor(item.base_value * sell_ratio)))


func accepts_sell(item: ItemData) -> bool:
	if item == null:
		return false
	if buy_types.is_empty():
		return true
	return item.item_type in buy_types
