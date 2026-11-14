class_name EnemyRangedAttackState
extends EnemyState

# 远程攻击：保持在理想距离，面向玩家，用装备栏里的武器射击。
# 玩家贴太近时后退；玩家跑远时转回追击。

func enter() -> void:
	enemy.stop_moving()


func update(_delta: float) -> void:
	if not enemy.has_target_in_sight():
		machine.change_state("search" if enemy.has_last_known() else "patrol")
		return

	var data = enemy.enemy_data
	var preferred: float = data.preferred_range if data != null else 8.0
	var retreat: float = data.retreat_range if data != null else 4.0
	var dist: float = enemy.get_distance_to_player()

	if dist > preferred * 1.3:
		machine.change_state("chase")
		return

	var tactical: Vector3 = enemy.get_tactical_move_target(Vector3.ZERO)
	if tactical != Vector3.ZERO:
		enemy.move_to_position(tactical)
	elif dist < retreat:
		enemy.move_away_from_player()
	else:
		enemy.stop_moving()

	enemy.face_player()
	enemy.try_ranged_attack()
