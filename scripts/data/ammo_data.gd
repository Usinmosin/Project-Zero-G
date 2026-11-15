extends ItemData
class_name AmmoData

@export var damage: float = 10.0          # 单发伤害（取决于子弹）
@export var is_default: bool = false      # 同口径的默认弹种（换弹/初始优先）
@export var damage_vs_biological: float = 1.0 # 对生物部位倍率
@export var damage_vs_mechanical: float = 1.0 # 对机械部位倍率
@export var damage_vs_armor: float = 1.0      # 对护甲耐久倍率
@export var projectile_speed: float = 60.0 # 飞行速度
@export var gravity: float = 9.8          # 下坠重力
@export var whiz_sound: AudioStream       # 子弹掠过玩家附近时的呼啸声
# 未来可以扩展：穿甲能力、破片几率等
