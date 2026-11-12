extends Resource
class_name ItemStack

# 物品堆叠实例：背包、容器、尸体、地上掉落物、武器槽位都用它
@export var item: ItemData
@export var count: int = 1
@export var weapon_state: WeaponState   # 仅武器有效
