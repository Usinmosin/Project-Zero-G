class_name EnemyDeadState
extends EnemyState

# 死亡：只负责停住，尸体逻辑在 Enemy._die() 里完成。

func enter() -> void:
	enemy.stop_moving()


func update(_delta: float) -> void:
	pass
