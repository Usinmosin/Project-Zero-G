extends Resource
class_name EquipmentLayoutData

# 一套装备栏布局（静态数据）：玩家与不同人形敌人可以共用或各自配置。

@export var id: String = ""
@export var display_name: String = ""
@export var slots: Array[EquipmentSlotData] = []


func get_slots_sorted() -> Array[EquipmentSlotData]:
	var out: Array[EquipmentSlotData] = []
	out.assign(slots)
	out.sort_custom(func(a: EquipmentSlotData, b: EquipmentSlotData) -> bool: return a.order < b.order)
	return out


func find_slot(slot_id: String) -> EquipmentSlotData:
	for s in slots:
		if s.id == slot_id:
			return s
	return null
