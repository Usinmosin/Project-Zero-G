extends Node
class_name RaidSession

# 一次 Raid 的计时与结算。
# 档案提交/回滚全部委托给 GameState.finish_raid()，本脚本只决定“成功还是失败”。
#   撤离成功      -> finish_raid(true)  -> 结算界面
#   阵亡/超时/放弃 -> finish_raid(false) -> 结算界面

@export var raid_duration: float = 900.0   # 地图没有配置时限时的兜底值

# 直接 F6 运行地图、没有 MapData 时使用的兜底刷怪配置
const DEFAULT_ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const DEFAULT_ROSTER := [
	preload("res://data/enemies/melee_scav.tres"),
	preload("res://data/enemies/ranged_scav_rifle.tres"),
	preload("res://data/enemies/ranged_scav_pistol.tres"),
	preload("res://data/enemies/quadruped_scav.tres"),
	preload("res://data/enemies/drone_scav.tres"),
	preload("res://data/enemies/turret_scav.tres"),
	preload("res://data/enemies/zombie_scav.tres"),
]

var _time_left: float = 0.0
var _is_active: bool = false
var _ended: bool = false


func _ready() -> void:
	add_to_group("raid_session")
	UiState.clear()
	CombatDirector.reset()
	ItemUI.close_all()

	# 正常流程：基地点击出击时 GameState.begin_raid() 已经建好快照与磁盘备份。
	# 直接用 F6 运行本地图时补一次，保证阵亡后仍能回滚。
	if not GameState.has_snapshot():
		GameState.snapshot()
		SaveSystem.save(GameState.profile)
		print("[Raid] 直接运行地图，已自行建立档案备份。")

	raid_duration = _resolve_duration()

	if not EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.connect(_on_player_died)
	if not EventBus.abandon_raid_requested.is_connected(_on_abandon_requested):
		EventBus.abandon_raid_requested.connect(_on_abandon_requested)

	_start_raid()
	_spawn_enemies()
	if Settings.level_music_enabled:
		if not MusicManager.play_level_music():
			push_warning("[Raid] 没有配置关卡场景音乐（scene_group = LEVEL）")
	# 关闭关卡音乐时：保留进入前正在播放的曲目，不做切换


func _resolve_duration() -> float:
	var map: MapData = GameState.current_map
	if map != null and map.raid_time_limit > 0.0:
		return map.raid_time_limit
	return raid_duration


func _start_raid() -> void:
	_time_left = raid_duration
	_is_active = true
	_ended = false
	print("[Raid] 行动开始，时限：", raid_duration, " 秒")


# ==================== 动态刷怪 ====================
# 地图场景里放若干 Marker3D 并加入 enemy_spawn 组；这里按 MapData 的数量/敌人池生成。
func _spawn_enemies() -> void:
	var markers := get_tree().get_nodes_in_group("enemy_spawn")
	if markers.is_empty():
		return

	var map: MapData = GameState.current_map
	var enemy_scene: PackedScene = DEFAULT_ENEMY_SCENE
	var roster: Array = DEFAULT_ROSTER
	var count_range := Vector2i(2, 4)
	var min_distance := 10.0

	if map != null:
		if map.enemy_scene != null:
			enemy_scene = map.enemy_scene

		# 优先用 MapData.enemy_roster_ids（注册表解析，Mod 友好）
		var resolved: Array = []
		for enemy_id in map.enemy_roster_ids:
			var enemy_data: EnemyData = ContentRegistry.get_enemy(enemy_id)
			if enemy_data != null:
				resolved.append(enemy_data)
			else:
				push_warning("[Raid] 未知敌人 id: " + enemy_id)
		if not resolved.is_empty():
			roster = resolved
		elif not map.enemy_roster.is_empty():
			roster = map.enemy_roster

		count_range = map.enemy_count_range
		min_distance = map.min_spawn_distance
		count_range = TurnService.get_enemy_count_range(map)

	var player = get_tree().get_first_node_in_group("player")
	var usable: Array = []
	for marker in markers:
		if player != null and marker.global_position.distance_to(player.global_position) < min_distance:
			continue
		usable.append(marker)
	if usable.is_empty():
		usable = markers.duplicate()

	usable.shuffle()
	var count := randi_range(count_range.x, count_range.y)
	count = mini(count, usable.size())

	var container = get_tree().get_first_node_in_group("enemy_container")
	if container == null:
		container = get_tree().current_scene

	for i in range(count):
		var data: EnemyData = null
		if not roster.is_empty():
			data = roster.pick_random() as EnemyData
		var enemy := enemy_scene.instantiate()
		if data != null:
			enemy.enemy_data = data
		container.add_child(enemy)
		enemy.global_position = (usable[i] as Node3D).global_position

	print("[Raid] 动态刷怪：%d 个敌人（可用刷新点 %d 个）" % [count, usable.size()])


# ==================== 调试：刷新敌人 ====================
func refresh_enemies() -> void:
	var container = get_tree().get_first_node_in_group("enemy_container")
	if container == null:
		container = get_tree().current_scene
	for child in container.get_children():
		child.queue_free()
	CombatDirector.reset()
	_spawn_enemies()
	print("[Raid] F1 刷新敌人完成")


# ==================== 对外查询（HUD 用） ====================
func get_time_left() -> float:
	return maxf(_time_left, 0.0)


func get_duration() -> float:
	return raid_duration


func is_active() -> bool:
	return _is_active


func is_ended() -> bool:
	return _ended


# ==================== 计时 ====================
func _process(delta: float) -> void:
	if not _is_active:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		_end_raid(false, "行动时间耗尽，你没能撤离。", "timeout")


# ==================== 触发来源 ====================
func _on_player_died() -> void:
	_end_raid(false, "你在行动中阵亡，本次带出的物资全部丢失。", "death")


func _on_abandon_requested() -> void:
	_end_raid(false, "你放弃了本次行动，本次获得的物资不会带出。", "abandon")


func _on_extracted() -> void:
	_end_raid(true, "你成功撤离，背包里的物资已带回基地。", "extract")


# ==================== 结算 ====================
func _end_raid(success: bool, reason: String, kind: String = "extract") -> void:
	if not _is_active or _ended:
		return
	_ended = true
	_is_active = false

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 关掉所有还开着的界面，避免叠在结算界面下面
	UiState.force_close_all()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 交给 GameState：成功则同步 + 提交，失败则回滚档案
	var summary: Dictionary = GameState.finish_raid(success, kind)

	var result = get_tree().get_first_node_in_group("raid_result")
	if result != null and result.has_method("show_result"):
		result.show_result(success, reason, summary)
	else:
		# 没有结算 UI 的极端情况：直接回基地，避免卡死
		push_warning("[Raid] 没找到结算界面，直接返回基地")
		get_tree().paused = false
		SceneManager.change_scene("res://scenes/base.tscn")
