extends Resource
class_name ItemStack

# 物品堆叠实例：背包、容器、尸体、地上掉落物、武器槽位都用它
@export var item: ItemData
@export var count: int = 1
@export var weapon_state: WeaponState   # 仅武器有效
@export var durability: float = -1.0    # 装备耐久；-1 = 未初始化（按 GearData.max_durability）


func get_gear_durability(gear: GearData) -> float:
	if gear == null:
		return 0.0
	if durability < 0.0:
		durability = gear.max_durability
	return clampf(durability, 0.0, gear.max_durability)


func get_gear_durability_ratio(gear: GearData) -> float:
	if gear == null or gear.max_durability <= 0.0:
		return 1.0
	return get_gear_durability(gear) / gear.max_durability


# 武器优先显示自定义名；其他物品用原始名字
func get_display_name() -> String:
	if item == null:
		return ""
	if weapon_state != null and weapon_state.custom_name.strip_edges() != "":
		return weapon_state.custom_name.strip_edges()
	return item.display_name
