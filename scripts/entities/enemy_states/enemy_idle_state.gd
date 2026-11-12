class_name EnemyIdleState
extends EnemyState

# 待机：站着不动；发现玩家/听到声音就追，有巡逻点就转巡逻。

func enter() -> void:
	enemy.stop_moving()


func update(_delta: float) -> void:
	if enemy.has_target_in_sight():
		machine.change_state("chase")
		return
	if enemy.has_last_known():
		machine.change_state("chase")
		return
	if enemy.has_patrol_points():
		machine.change_state("patrol")
