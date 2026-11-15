extends ItemData
class_name GearData

# 可穿戴装备（头 / 身体 / 手 / 腿 / 弹挂 / 未来义体）
# gear_slot 对应 EquipmentSlotData.id，例如 "helmet" / "armor" / "hands" / "legs"
# covered_slots 只在 body 装备（gear_slot == "armor"）上生效：
#   覆盖其他部位后，那些装备槽会被锁定，不能穿装备。
# 其他部位装备的 covered_slots 会被忽略。

@export var gear_slot: String = ""
@export var armor_value: float = 0.0        # 基础护甲值（按部位覆盖生效）
@export var armor_profile: Dictionary = {} # 可选：{"head": 10.0, "thorax": 30.0}
@export var max_durability: float = 100.0  # 护甲耐久上限
@export var durability_loss_mult: float = 0.25 # 每点伤害损失的耐久倍率
@export var status_resistance: Dictionary = {} # 流血/燃烧/中毒/EMP 抗性
@export var covered_slots: Array[String] = [] # 仅 body：["helmet","hands","legs"]
@export var extra_capacity: float = 0.0     # 预留：弹挂增加的背包容积


func is_body_armor() -> bool:
	return gear_slot == "armor"


func get_covered_slots() -> Array[String]:
	if not is_body_armor():
		return []
	return covered_slots


# 兼容 head / helmet 两种写法
func covers_slot(slot_id: String) -> bool:
	var covered := get_covered_slots()
	if covered.has(slot_id):
		return true
	if slot_id == "helmet" and covered.has("head"):
		return true
	if slot_id == "head" and covered.has("helmet"):
		return true
	return false


func covers_part(part_id: String) -> bool:
	var slots: Array[String] = []
	for slot_id in get_covered_slots():
		slots.append(slot_id)
	if gear_slot == "helmet":
		slots.append("helmet")
	elif gear_slot == "armor":
		slots.append("armor")
	elif gear_slot == "hands":
		slots.append("hands")
	elif gear_slot == "legs":
		slots.append("legs")

	for slot_id in slots:
		match slot_id:
			"helmet", "head":
				if part_id == "head":
					return true
			"armor", "body":
				if part_id in ["thorax", "stomach"]:
					return true
			"hands":
				if part_id in ["left_arm", "right_arm"]:
					return true
			"legs":
				if part_id in ["left_leg", "right_leg"]:
					return true
	return false


func get_armor_for_part(part_id: String) -> float:
	if not covers_part(part_id):
		return 0.0
	if armor_profile.has(part_id):
		return float(armor_profile[part_id])
	return armor_value
