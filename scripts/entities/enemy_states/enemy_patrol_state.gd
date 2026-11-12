class_name EnemyPatrolState
extends EnemyState

# 巡逻：在 enemy_patrol 组的点之间移动，每到一个点停留 patrol_wait 秒。
# 看到玩家或听到声音（has_last_known）就转追击。

var _target: Vector3 = Vector3.ZERO
var _wait: float = 0.0


func enter() -> void:
	_wait = 0.0
	if enemy.has_patrol_points():
		_target = enemy.get_next_patrol_point()
	else:
		machine.change_state("idle")


func update(delta: float) -> void:
	if enemy.has_target_in_sight():
		machine.change_state("chase")
		return
	if enemy.has_last_known():
		machine.change_state("chase")
		return
	if not enemy.has_patrol_points():
		machine.change_state("idle")
		return

	if _wait > 0.0:
		enemy.stop_moving()
		enemy.scan(delta, 0.8)
		_wait -= delta
		if _wait <= 0.0:
			_target = enemy.get_next_patrol_point()
		return

	var dist := Vector2(enemy.global_position.x - _target.x, enemy.global_position.z - _target.z).length()
	if dist < 1.2:
		_wait = enemy.get_patrol_wait()
		enemy.stop_moving()
		return

	enemy.move_to_position(_target)
	enemy.face_position(_target)
