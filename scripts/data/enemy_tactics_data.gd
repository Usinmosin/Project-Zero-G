extends Resource
class_name EnemyTacticsData

# 敌人战术参数（可被 EnemyData 引用）。默认不改变旧敌人行为。

@export var enabled: bool = true
@export var squad_radius: float = 25.0
@export var update_interval: float = 0.6
@export var cover_search_radius: float = 9.0
@export var cover_candidates: int = 10
@export var flank_distance: float = 4.0
@export var prefer_cover_roles: bool = true
@export var use_cover_markers: bool = true
