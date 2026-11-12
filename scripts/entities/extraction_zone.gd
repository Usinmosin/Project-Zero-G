extends Area3D

# 撤离点：玩家在区域内停留 extract_time 秒即撤离成功。
# 碰撞配置（与文档 5.1 一致）：Layer = 5(interactable, 值 16) / Mask = 1(player, 值 1)

@export var extract_time: float = 5.0 # 需要停留的秒数

var _player_inside: bool = false
var _timer: float = 0.0


func _ready() -> void:
	add_to_group("extraction_zone")
	# 【修复】Layer 值必须是 16（第 5 层），之前写成 5 会点亮第 1、3 层
	collision_layer = 16
	collision_mask = 1

	# 撤离停留时间由当前地图配置决定（基地出击时会设置 GameState.current_map）
	var map: MapData = GameState.current_map
	if map != null and map.extraction_hold_time > 0.0:
		extract_time = map.extraction_hold_time

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	print("[撤离点] 初始化完成，Layer=", collision_layer, " Mask=", collision_mask, " 停留 ", extract_time, " 秒")


# ==================== 供 HUD 查询的接口 ====================
func is_player_inside() -> bool:
	return _player_inside


func get_hold_time() -> float:
	return extract_time


func get_hold_elapsed() -> float:
	if not _player_inside:
		return 0.0
	return clampf(extract_time - _timer, 0.0, extract_time)


# ==================== 触发 ====================
func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = true
		_timer = extract_time
		print("[撤离点] 玩家进入，开始倒计时 ", extract_time, " 秒")


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
		print("[撤离点] 玩家离开，撤离中断")


func _process(delta: float) -> void:
	if not _player_inside:
		return

	_timer -= delta
	if _timer <= 0.0:
		_player_inside = false
		_did_extract()


func _did_extract() -> void:
	print("[撤离点] 倒计时结束，准备执行撤离")
	var session = get_tree().get_first_node_in_group("raid_session")
	if session and session.has_method("_on_extracted"):
		session._on_extracted()
	else:
		push_error("[撤离点] 场景里找不到可用的 RaidSession")
