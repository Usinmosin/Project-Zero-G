extends Node

# 战斗状态判定：Raid 内任意敌人处于追击/攻击/搜索 -> 战斗；全部脱战 -> 结束。
# 只发状态变化信号，音乐/AI 导演等订阅 EventBus.combat_state_changed。

var _active: bool = false
var _poll_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func reset() -> void:
	_active = false
	_poll_timer = 0.0


func _process(delta: float) -> void:
	if get_tree().get_first_node_in_group("raid_session") == null:
		return
	_poll_timer -= delta
	if _poll_timer > 0.0:
		return
	_poll_timer = 0.2

	var any := false
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy != null and enemy.has_method("is_in_combat") and enemy.is_in_combat():
			any = true
			break
	if any == _active:
		return
	_active = any
	EventBus.combat_state_changed.emit(any)
	print("[战斗] 战斗音乐状态：", "进入战斗" if any else "脱离战斗")
