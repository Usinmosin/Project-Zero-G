class_name EnemySearchState
extends EnemyState

# 搜索：前往最后已知位置；到达后原地转头观察 search_duration 秒。
# 看到玩家立即追击；超时则忘掉目标并回去巡逻。

var _timer: float = 0.0


func enter() -> void:
	_timer = enemy.get_search_duration()
	enemy.stop_moving()


func update(delta: float) -> void:
	if enemy.has_target_in_sight():
		machine.change_state("chase")
		return
	if not enemy.has_last_known():
		machine.change_state("patrol")
		return

	if enemy.get_distance_to_last_known() > 1.5:
		enemy.move_to_last_known()
		enemy.face_position(enemy.get_last_known_position())
		return

	enemy.stop_moving()
	enemy.scan(delta, 1.5)
	_timer -= delta
	if _timer <= 0.0:
		enemy.clear_last_known()
		machine.change_state("patrol")
