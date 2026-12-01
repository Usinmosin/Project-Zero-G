extends ItemData
class_name AttachmentData

# 武器配件。继承 ItemData，所以是物品：能进背包、能买卖、能掉落。
# - slot_id 决定装到哪个改装接口（muzzle/optic/grip/magazine/stock/fire_control）
# - granted_tags：装上去后给武器加的标签（可同时获得对应技能经验）
# - 属性修正是“修正值/倍率”，由 AttachmentService 叠加到武器上
# - icon：背包/UI 图标；weapon_overlay：旧版单张静态 overlay（兼容）
# - visuals：按武器配置的 2D 图层（frames 可跟随底枪动画；没有美术则不显示）

@export_group("系列 / 部件")
@export var series: StringName = &""            # 空 = 通用；非空只装到同系列武器（如 pistol_m9）
enum PartKind { NONE = 0, BARREL = 1, ACTION = 2 }
@export var part_kind: PartKind = PartKind.NONE # 部件槽用：枪管 / 枪机
@export var part_max_durability: float = 0.0    # 部件耐久上限（0 = 普通配件，不吃耐久）
@export var part_wear_mult: float = 1.0         # 部件每发磨损倍率
@export var jam_threshold_delta: float = 0.0    # 枪机：卡壳阈值增减（预留）
@export var jam_chance_delta: float = 0.0       # 枪机：卡壳率增减（预留）
@export_group("改装")
@export var slot_id: String = ""                 # 装到哪个接口
@export var tags: Array[String] = []              # 兼容标签（与武器接口 allowed_tags 匹配）
@export var granted_tags: Array[String] = []     # 装上去后给武器加的标签
@export var removed_tags: Array[String] = []     # 装上去后从有效标签移除（类别替换，如栓动→自动）
@export var adapter_slot_id: String = ""          # 非空：转接口内部可再装一个配件
@export var adapter_allowed_tags: Array[String] = [] # 转接口内部允许的配件标签
@export var weapon_overlay: Texture2D            # 旧版单张静态 overlay（兼容）
@export var visuals: Array[AttachmentVisualData] = []  # 新：多武器/逐帧图层

enum FireModeOverride {
	INHERIT = 0,
	SEMI = 1,
	FULL_AUTO = 2,
}
@export var fire_mode_override: FireModeOverride = FireModeOverride.INHERIT  # 改件覆盖武器本身连发

@export_group("安装限制（未来改枪台）")
@export var requires_workbench: bool = false          # true：只能在基地改枪台装卸，战局内不能
@export var required_skill_id: String = ""             # 例如 gunsmithing
@export var required_skill_level: int = 0
@export var required_items: Array[CraftIngredientData] = []

@export_group("属性修正")
@export var ergonomics_delta: float = 0.0        # 人机功效增减
@export var spread_delta: float = 0.0            # 散布增减（度）：正=更散，负=更准
@export var spread_mult: float = 1.0             # 散布倍率（<1 更准，>1 更散）
@export var recoil_pitch_mult: float = 1.0       # 后坐上抬倍率
@export var recoil_yaw_mult: float = 1.0         # 后坐左右倍率
@export var recoil_recovery_mult: float = 1.0    # 后坐回正倍率
@export var weight_delta: float = 0.0            # 重量增减（kg）
@export var magazine_ammo_bonus: int = 0         # 弹匣容量增减
@export var fire_rate_mult: float = 1.0          # 射速倍率（<1 更快）
@export var aim_fov_override: float = 0.0        # >0：装上去后瞄准 FOV 取这个值（倍镜）


func fits_slot(target_slot_id: String) -> bool:
	return slot_id != "" and slot_id == target_slot_id


func is_adapter() -> bool:
	return adapter_slot_id != ""


func accepts_inner(attachment: AttachmentData) -> bool:
	if not is_adapter() or attachment == null:
		return false
	if not attachment.fits_slot(adapter_slot_id):
		return false
	if adapter_allowed_tags.is_empty():
		return true
	for tag in attachment.tags:
		if adapter_allowed_tags.has(tag):
			return true
	return false


# 找这把武器对应的美术层；没有配置/没有贴图时返回 null（不显示）
func get_visual_for_weapon(weapon_id: String) -> AttachmentVisualData:
	var wildcard: AttachmentVisualData = null
	for visual in visuals:
		if visual == null or not visual.has_art():
			continue
		if visual.weapon_id == weapon_id:
			return visual
		if visual.weapon_id == "" and wildcard == null:
			wildcard = visual
	if wildcard != null:
		return wildcard

	# 兼容旧字段：一张静态图，任意武器通用
	if weapon_overlay != null:
		var legacy := AttachmentVisualData.new()
		legacy.texture = weapon_overlay
		return legacy
	return null
