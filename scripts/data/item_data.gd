extends Resource
class_name ItemData

# 所有物品的基类。武器也继承它（WeaponData extends ItemData）
# 具体实例存为 .tres，放 res://data/items/ 或 res://data/weapons/

enum ItemType {
	MATERIAL = 0,   # 材料
	AMMO = 1,       # 弹药
	MEDICAL = 2,    # 医疗
	LOOT = 3,       # 战利品
	WEAPON = 4,     # 武器
	GEAR = 5,       # 可穿戴装备（服装/头盔/防弹衣/弹挂）
	ATTACHMENT = 6, # 武器配件（改装配件）
	BODY_MOD = 7,   # 身体变异 / 器官改造
	TOOL = 8,       # 工作台 / 医疗终端工具
	THROWABLE = 9,  # 投掷物 / 爆炸物（手榴弹、EMP 等）
}

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D   # UI / 地面掉落物共用同一张 2D 贴图
@export var volume: float = 1.0
@export var weight: float = 0.1
@export var max_stack: int = 1
@export var base_value: int = 10
@export var item_type: ItemType = ItemType.MATERIAL
@export var caliber: String = ""
@export var craft_recipe: CraftRecipeData  # 可选：制造配方（旧字段，保留兼容）
@export var craft_recipes: Array[CraftRecipeData] = []  # 同一物品的多个配方变体

@export_group("材料")
@export var material_tags: Array[String] = []      # metal / sheet / cloth / electronic ...
@export var material_form: StringName = &""         # scrap / plate / wire / powder ...
@export var material_tier: int = 0                  # 0 原料 / 1 精炼 / 2 组件
