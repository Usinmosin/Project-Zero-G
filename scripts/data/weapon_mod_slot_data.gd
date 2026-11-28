extends Resource
class_name WeaponModSlotData

# 武器改装接口（静态数据）。
# enabled=false 表示该武器这个接口锁死；即使 WeaponData.modding_enabled=true 也不能用。
# 未来 Mod 作者可以给武器加自己的接口/标签，不改核心代码。

enum PartKind { NONE = 0, BARREL = 1, ACTION = 2 }

@export var id: String = ""                  # muzzle / optic / grip / magazine / stock / barrel / action
@export var part_kind: PartKind = PartKind.NONE   # 部件槽：枪管 / 枪机，多了耐久条
@export var display_name: String = ""
@export var enabled: bool = false             # 这个接口是否对玩家开放
@export var allowed_tags: Array[String] = []  # 未来附件筛选：suppressor / scope / foregrip ...
@export_multiline var description: String = ""
