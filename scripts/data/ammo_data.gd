extends ItemData
class_name AmmoData

@export var damage: float = 10.0          # 单发伤害（取决于子弹）
@export var pellets_per_shot: int = 1     # 这发子弹内含几颗弹丸（霰弹 8，独头弹 1）
@export var is_default: bool = false      # 同口径的默认弹种（换弹/初始优先）
@export var damage_vs_biological: float = 1.0 # 对生物部位倍率
@export var damage_vs_mechanical: float = 1.0 # 对机械部位倍率
@export var damage_vs_armor: float = 1.0      # 对护甲耐久倍率
@export var projectile_speed: float = 60.0 # 飞行速度
@export var gravity: float = 9.8          # 下坠重力
@export var whiz_sound: AudioStream       # 子弹掠过玩家附近时的呼啸声

@export_group("命中音效")
@export var impact_sound: AudioStream        # 打中墙/地面等硬表面；留空用默认
@export var impact_flesh_sound: AudioStream  # 打中生物；留空用默认

@export_group("命中效果")
@export_range(0.0, 1.0, 0.05) var bleed_chance: float = 0.0
@export var bleed_damage: float = 1.0      # 每秒伤害
@export var bleed_duration: float = 5.0
@export_range(0.0, 1.0, 0.05) var burn_chance: float = 0.0
@export var burn_damage: float = 2.0
@export var burn_duration: float = 4.0
@export_range(0.0, 1.0, 0.05) var poison_chance: float = 0.0
@export var poison_damage: float = 1.0
@export var poison_duration: float = 6.0
@export_range(0.0, 1.0, 0.05) var emp_chance: float = 0.0
@export var emp_damage: float = 2.0
@export var emp_duration: float = 3.0
