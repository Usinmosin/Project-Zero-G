extends Resource
class_name MapData

@export var id: String = ""
@export var display_name: String = ""
@export var scene: PackedScene
@export var scene_path: String = ""   # Mod 地图：相对包根的场景路径（如 maps/custom.tscn）
@export var min_level: int = 1
@export var enemy_count_range: Vector2i = Vector2i(5, 10)
@export var enemy_scene: PackedScene                  # 默认 res://scenes/entities/enemy.tscn
@export var enemy_roster: Array[EnemyData] = []       # 旧字段：直接引用敌人资源（兼容旧地图）
@export var enemy_roster_ids: Array[String] = []      # 新字段：敌人 id（core:melee_scav / modid:xxx）
@export var min_spawn_distance: float = 12.0          # 刷新点离玩家至少这么远
@export var raid_time_limit: float = 600.0
@export var extraction_hold_time: float = 5.0
