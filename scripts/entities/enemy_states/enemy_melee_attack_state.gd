class_name EnemyMeleeAttackState
extends EnemyState

# 近战攻击：贴身后按间隔造成伤害。

func enter() -> void:
	enemy.stop_moving()


func update(_delta: float) -> void:
	if not enemy.has_target_in_sight():
		machine.change_state("search" if enemy.has_last_known() else "patrol")
		return

	var data = enemy.enemy_data
	var melee_range: float = data.attack_range if data != null else 1.5
	if enemy.get_distance_to_player() > melee_range * 1.15:
		machine.change_state("chase")
		return

	enemy.stop_moving()
	enemy.face_player()
	enemy.try_melee_attack()
