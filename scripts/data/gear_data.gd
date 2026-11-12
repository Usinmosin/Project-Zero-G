extends ItemData
class_name GearData

# 可穿戴装备（服装 / 头盔 / 防弹衣 / 弹挂）
# equipment_slot 对应 EquipmentSlotData.id，例如 "armor" / "helmet" / "rig"

@export var gear_slot: String = ""
@export var armor_value: float = 0.0        # 预留：减伤
@export var extra_capacity: float = 0.0     # 预留：弹挂增加的背包容积
