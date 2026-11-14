extends Resource
class_name ItemStack

# 物品堆叠实例：背包、容器、尸体、地上掉落物、武器槽位都用它
@export var item: ItemData
@export var count: int = 1
@export var weapon_state: WeaponState   # 仅武器有效


# 武器优先显示自定义名；其他物品用原始名字
func get_display_name() -> String:
	if item == null:
		return ""
	if weapon_state != null and weapon_state.custom_name.strip_edges() != "":
		return weapon_state.custom_name.strip_edges()
	return item.display_name
