extends Resource
class_name EquipmentSlotData

# 装备槽定义（静态数据）：一个槽能放什么，由这里描述。
# 未来的服装 / 头盔 / 防弹衣 / 弹挂都只需要加槽 + 加 GearData 物品，不用改代码。

enum Kind {
	WEAPON_LONG = 0,     # 长枪（0/1 主武器槽）
	WEAPON_SIDEARM = 1,  # 手枪（标签判定）
	GEAR = 2,            # 头 / 身体 / 手 / 腿 / 弹挂
	CYBERWARE = 3,       # 未来义体/器官：独立槽，不与身体装备共用部位
}

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.GEAR
@export var gear_slot: String = ""   # kind == GEAR 时，匹配 GearData.gear_slot
@export var order: int = 0           # 界面显示顺序


func accepts(item: ItemData) -> bool:
	if item == null:
		return false

	match kind:
		Kind.WEAPON_LONG:
			var wd := item as WeaponData
			return wd != null and wd.weapon_class == WeaponData.WeaponClass.LONG
		Kind.WEAPON_SIDEARM:
			var wd2 := item as WeaponData
			return wd2 != null and wd2.is_pistol()
		Kind.GEAR:
			var gd := item as GearData
			if gd == null:
				return false
			return gear_slot == "" or gd.gear_slot == gear_slot
		Kind.CYBERWARE:
			var cd := item as GearData
			return cd != null and gear_slot != "" and cd.gear_slot == gear_slot

	return false


func is_weapon_slot() -> bool:
	return kind == Kind.WEAPON_LONG or kind == Kind.WEAPON_SIDEARM
