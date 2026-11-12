class_name EnemyChaseState
extends EnemyState

# 追击：看得见玩家就追到攻击距离；丢失目标就去最后已知位置搜索。

func update(_delta: float) -> void:
	if enemy.has_target_in_sight():
		var data = enemy.enemy_data
		var dist: float = enemy.get_distance_to_player()

		if data != null and data.behavior == EnemyData.Behavior.RANGED:
			if dist <= data.preferred_range:
				machine.change_state("attack_ranged")
				return
		else:
			var melee_range: float = data.attack_range if data != null else 1.5
			if dist <= melee_range:
				machine.change_state("attack_melee")
				return

		enemy.move_towards_player()
		enemy.face_player()
		return

	if enemy.has_last_known():
		if enemy.get_distance_to_last_known() <= 1.5:
			machine.change_state("search")
			return
		enemy.move_to_last_known()
		enemy.face_position(enemy.get_last_known_position())
		return

	machine.change_state("patrol" if enemy.has_patrol_points() else "idle")
