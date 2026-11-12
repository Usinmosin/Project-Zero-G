class_name EnemyState
extends RefCounted

# 敌人状态基类。状态只描述“行为”，移动/开火/受伤等具体能力由 Enemy 提供。
# 这样加新行为只需要加一个状态脚本 + 在 Enemy 里注册，不用改一坨 if/else。

var enemy = null      # Enemy 节点（用无类型避免和 Enemy 的循环类型引用）
var machine = null    # EnemyStateMachine


func enter() -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass
