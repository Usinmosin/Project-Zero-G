extends Resource
class_name EnemyData

# 敌人静态数据：近战/远程、外观、装备、掉落都在这里配置。
# 新增敌人种类 = 新建一个 .tres，不需要写代码（除非要加全新行为状态）。

enum Behavior {
	MELEE = 0,   # 近战：追到身边打
	RANGED = 1,  # 远程：保持距离用武器射击
}

enum BodyPlan {
	HUMANOID = 0,  # 人形：7 部位命中盒
	QUADRUPED = 1, # 四足：低矮身体 + 前部弱点
	DRONE = 2,     # 无人机：悬浮，无重力
	TURRET = 3,    # 固定炮塔：不移动，可转向
}

@export_group("基础")
@export var id: String = ""
@export var body_plan: BodyPlan = BodyPlan.HUMANOID
@export var is_biological: bool = true   # false = 机械体：免疫流血/中毒/燃烧，吃 EMP
@export var hover_height: float = 1.8    # 仅 DRONE：悬浮在目标上方的高度
@export var display_name: String = "拾荒者"
@export var max_health: float = 30.0
@export var move_speed: float = 2.0
@export var tint_color: Color = Color(0.62, 0.18, 0.72, 1)   # 胶囊颜色：紫色近战 / 黄色远程
@export var corpse_volume: float = 20.0

@export_group("外观（临时精灵图）")
@export var sprite: Texture2D                # 世界内的立绘；为空则用场景默认占位图
@export var sprite_modulate: Color = Color.WHITE  # 染色：近战偏红 / 远程偏黄
@export var sprite_height: float = 1.85      # 立绘在世界里的高度（米）
@export var hide_mesh: bool = true           # 有立绘时隐藏胶囊网格

@export_group("受击表现")
@export var blood_amount: int = 16              # 每次命中的血粒子数量；0 = 不出血（机械体）
@export var blood_color: Color = Color(0.55, 0.02, 0.02, 1)
@export var scream_streams: Array[AudioStream] = []   # 2 个以上惨叫变体；空 = 不惨叫
@export_range(0.4, 2.0, 0.01) var scream_pitch_min: float = 0.92
@export_range(0.4, 2.0, 0.01) var scream_pitch_max: float = 1.12
@export var scream_volume_db: float = -2.0
@export var scream_cooldown: float = 0.45
@export var scream_max_distance: float = 30.0

@export_group("行为")
@export var behavior: Behavior = Behavior.MELEE
@export var squad_id: String = ""                 # 同 id 的敌人共享战术角色
@export var tactics: EnemyTacticsData             # 可选：掩体/侧翼/小队战术
@export var sight_range: float = 28.0
@export var attack_range: float = 1.5
@export var attack_interval: float = 1.0
@export var attack_damage: float = 10.0
@export var preferred_range: float = 9.0    # 远程：保持的理想距离
@export var retreat_range: float = 4.0      # 远程：玩家靠太近时后退
@export var fire_interval: float = 1.1      # 远程：AI 的开火间隔（不完全等于武器 fire_rate）
@export var accuracy_spread_deg: float = 3.0
@export var aim_height: float = 1.0

@export_group("体型预设")
@export var body_radius: float = 0.4
@export var body_height: float = 1.8
@export var body_offset_y: float = 0.9

@export_group("感知 / 巡逻")
@export var sight_angle_deg: float = 110.0       # 视锥总角度（度）
@export var hearing_range: float = 24.0          # 能听到枪声/脚步的最大距离
@export var search_duration: float = 5.0         # 到达最后已知位置后搜索多久
@export var patrol_wait: float = 2.0             # 每个巡逻点停留时间

@export_group("装备栏")
@export var equipment_layout: EquipmentLayoutData
@export var primary_weapon: WeaponData       # 长枪类会进主武器槽，短枪类自动进副武器槽
@export var sidearm: WeaponData
@export var armor_item: ItemData
@export var helmet_item: ItemData
@export var hands_item: ItemData
@export var legs_item: ItemData
@export var rig_item: ItemData

@export_group("掉落")
@export var carried_items: Array[ItemStack] = []
@export var ammo_drop_id: String = ""          # 已弃用：子弹口径自动跟随 primary_weapon / sidearm
@export var ammo_drop_count: int = 0           # 掉多少发；口径由实际装备的武器决定
@export_range(0.0, 1.0, 0.05) var equipment_drop_chance: float = 0.35  # 护甲/头盔/弹挂的掉落概率（武器必掉）
@export var weapon_pool: Array[WeaponData] = []   # 预留：随机武器池
@export var loot_table: LootTableData             # 额外掉落表（建议只放药品/装备，不放开子弹）


# ==================== 体型便利方法 ====================
func is_humanoid() -> bool:
	return body_plan == BodyPlan.HUMANOID


func is_flying() -> bool:
	return body_plan == BodyPlan.DRONE


func is_static() -> bool:
	return body_plan == BodyPlan.TURRET


func is_mechanical() -> bool:
	return not is_biological
