class_name EnemyPerception
extends Node

# 敌人感知：视锥 + 遮挡 + 听觉。
# 视锥用 EnemyData.sight_angle_deg，遮挡用世界层（4）射线检测。
# 听觉由 Enemy 订阅 EventBus.noise_emitted（枪声/脚步）处理。

@export var eye_height: float = 1.5

var _enemy: Enemy = null


func _ready() -> void:
	_enemy = get_parent() as Enemy


func can_see_player() -> bool:
	if _enemy == null or _enemy.is_dead():
		return false
	var player := _enemy.get_player()
	if player == null:
		return false

	var to := player.global_position - _enemy.global_position
	to.y = 0.0
	var dist := to.length()
	if dist > _enemy.get_sight_range():
		return false
	if dist < 2.5:
		return _has_line_of_sight(player)

	var forward := -_enemy.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var dir := to.normalized()
	var half_angle := deg_to_rad(_enemy.get_sight_angle_deg() * 0.5)
	if forward.dot(dir) < cos(half_angle):
		return false

	return _has_line_of_sight(player)


func _has_line_of_sight(player: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = _enemy.get_world_3d().direct_space_state
	if space == null:
		return true
	var from := _enemy.global_position + Vector3.UP * eye_height
	var target := player.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, target, 4)  # 只挡地形
	query.exclude = [_enemy.get_rid()]
	var hit := space.intersect_ray(query)
	return hit.is_empty()
