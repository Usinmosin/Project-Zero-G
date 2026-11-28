extends ItemData
class_name ThrowableData

# 投掷物/爆炸物数据。新增手榴弹只需新建一份 .tres，不需要写新脚本。
# 行为由 detonation_type 决定：破片 / 高爆 / EMP。

enum DetonationType {
	FRAGMENTATION = 0, # 破片：按 fragment_count 发射独立破片射线，每片带伤害 + 流血
	HIGH_EXPLOSIVE = 1, # 高爆：按爆炸半径和距离衰减造成范围伤害
	EMP = 2,            # EMP：对机械体高伤 + EMP 持续伤害 + 短暂瘫痪
}

enum VisualStyle {
	STICK = 0,    # 木柄手榴弹
	SPHERE = 1,   # 球形高爆弹
	CANISTER = 2, # 圆柱/罐状 EMP
}

@export_group("投掷")
@export var detonation_type: DetonationType = DetonationType.FRAGMENTATION
@export var visual_style: VisualStyle = VisualStyle.STICK
@export var throw_speed: float = 15.0          # 初速度 m/s
@export var throw_upward: float = 0.18         # 抬升比例
@export var fuse_time: float = 3.5             # 从出手开始计时
@export var throw_cooldown: float = 0.8
@export var bounce: float = 0.25
@export var body_color: Color = Color(0.38, 0.23, 0.12)
@export var body_radius: float = 0.075
@export var body_height: float = 0.34

@export_group("爆炸")
@export var explosion_radius: float = 0.0      # 0 = 不做范围爆炸
@export var explosion_damage: float = 0.0
@export var explosion_min_damage: float = 0.0
@export var damage_vs_biological: float = 1.0
@export var damage_vs_mechanical: float = 1.0
@export var damage_vs_armor: float = 1.0
@export var affects_player: bool = true

@export_group("破片")
@export var fragment_count: int = 0
@export var fragment_damage: float = 0.0
@export var fragment_range: float = 14.0
@export var bleed_chance: float = 0.0
@export var bleed_damage: float = 1.0
@export var bleed_duration: float = 5.0

@export_group("EMP")
@export var emp_damage: float = 0.0            # 每次 EMP tick 的机械伤害
@export var emp_duration: float = 6.0
@export var emp_stun_duration: float = 4.0     # 机械体完全停止行动的时间

@export_group("表现")
@export var damage_type_label: String = "破片"
@export var explosion_color: Color = Color(1.0, 0.45, 0.15)
@export var explosion_scale: float = 1.0
@export var explosion_sound: AudioStream
@export var explosion_volume_db: float = 2.0
@export var bounce_sound: AudioStream
@export var pin_sound: AudioStream


func _init() -> void:
	item_type = ItemType.THROWABLE


func is_fragmentation() -> bool:
	return detonation_type == DetonationType.FRAGMENTATION


func is_high_explosive() -> bool:
	return detonation_type == DetonationType.HIGH_EXPLOSIVE


func is_emp() -> bool:
	return detonation_type == DetonationType.EMP
