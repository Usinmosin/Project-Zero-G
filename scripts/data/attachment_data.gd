extends ItemData
class_name AttachmentData

# 武器配件。继承 ItemData，所以是物品：能进背包、能买卖、能掉落。
# - slot_id 决定装到哪个改装接口（muzzle/optic/grip/magazine/stock/fire_control）
# - granted_tags：装上去后给武器加的标签（可同时获得对应技能经验）
# - 属性修正是“修正值/倍率”，由 AttachmentService 叠加到武器上
# - icon：背包/UI 图标；weapon_overlay：装在武器上的 2D 美术（可选）

@export_group("改装")
@export var slot_id: String = ""                 # 装到哪个接口
@export var granted_tags: Array[String] = []     # 装上去后给武器加的标签
@export var weapon_overlay: Texture2D            # 装在武器上的美术（可选）

@export_group("属性修正")
@export var ergonomics_delta: float = 0.0        # 人机功效增减
@export var recoil_pitch_mult: float = 1.0       # 后坐上抬倍率
@export var recoil_yaw_mult: float = 1.0         # 后坐左右倍率
@export var recoil_recovery_mult: float = 1.0    # 后坐回正倍率
@export var weight_delta: float = 0.0            # 重量增减（kg）
@export var magazine_ammo_bonus: int = 0         # 弹匣容量增减
@export var fire_rate_mult: float = 1.0          # 射速倍率（<1 更快）


func fits_slot(target_slot_id: String) -> bool:
	return slot_id != "" and slot_id == target_slot_id
