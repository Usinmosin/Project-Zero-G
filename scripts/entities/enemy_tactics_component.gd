class_name EnemyTacticsComponent
extends Node

# 模块化战术组件：小队角色 / 侧翼 / 掩体点。
# 不改状态机；Enemy 只需要在移动时询问 get_move_target()。
# 以后要加“包抄/压制/撤退”只需扩展这里的角色和 target，不碰 Enemy 核心。

enum Role {
	POINT = 0,
	FLANK = 1,
	SUPPORT = 2,
}

@export var tactics: EnemyTacticsData
@export var eye_height: float = 1.2

var _enemy: Enemy = null
var _role: int = Role.POINT
var _cover_position: Vector3 = Vector3.ZERO
var _flank_position: Vector3 = Vector3.ZERO
var _has_cover: bool = false
var _has_flank: bool = false
var _timer: float = 0.0


func _ready() -> void:
	_enemy = get_parent() as Enemy


func setup(data: EnemyTacticsData) -> void:
	tactics = data
	_timer = 0.0


func _physics_process(delta: float) -> void:
	if _enemy == null or _enemy.is_dead() or tactics == null or not tactics.enabled:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = maxf(tactics.update_interval, 0.2)
	_rebuild()


func get_move_target(default_target: Vector3) -> Vector3:
	if _enemy == null or _enemy.is_dead():
		return default_target
	if _role == Role.FLANK and _has_flank:
		return _flank_position
	if _role == Role.SUPPORT and _has_cover:
		return _cover_position
	return default_target


func get_role() -> int:
	return _role


func get_role_name() -> String:
	match _role:
		Role.FLANK:
			return "flank"
		Role.SUPPORT:
			return "support"
		_:
			return "point"


func has_cover() -> bool:
	return _has_cover


func get_cover_position() -> Vector3:
	return _cover_position


func _rebuild() -> void:
	var player := _enemy.get_player()
	if player == null or _enemy.enemy_data == null:
		return
	var squad_id := _enemy.enemy_data.squad_id
	var mates: Array[Enemy] = []
	if squad_id != "":
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Enemy and not e.is_dead() and e.enemy_data != null and e.enemy_data.squad_id == squad_id:
				mates.append(e)
	mates.sort_custom(func(a: Enemy, b: Enemy): return int(a.get_instance_id()) < int(b.get_instance_id()))
	var index := 0
	for i in range(mates.size()):
		if mates[i] == _enemy:
			index = i
			break
	_role = index % 3 if mates.size() > 1 else Role.POINT

	_has_flank = false
	_flank_position = Vector3.ZERO
	_has_cover = false
	_cover_position = Vector3.ZERO

	var to_player := player.global_position - _enemy.global_position
	to_player.y = 0.0
	if to_player.length() < 0.01:
		return
	to_player = to_player.normalized()
	if _role == Role.FLANK:
		var side := Vector3(-to_player.z, 0.0, to_player.x)
		var sign := -1.0 if index % 2 == 0 else 1.0
		_flank_position = player.global_position + side * sign * tactics.flank_distance - to_player * 1.5
		_has_flank = true
	elif _role == Role.SUPPORT and tactics.prefer_cover_roles:
		_find_cover(player)


func _find_cover(player: Node3D) -> void:
	# 优先用地图作者摆放的 enemy_cover 掩体点；没有时才做射线采样
	if tactics.use_cover_markers:
		var best_marker: Node3D = null
		var best_dist := INF
		for marker in get_tree().get_nodes_in_group("enemy_cover"):
			if not (marker is Node3D):
				continue
			var m := marker as Node3D
			var d := _enemy.global_position.distance_to(m.global_position)
			if d > tactics.cover_search_radius * 1.6 or d >= best_dist:
				continue
			if _marker_blocks_player(m, player):
				best_dist = d
				best_marker = m
		if best_marker != null:
			_cover_position = best_marker.global_position
			_has_cover = true
			return

	var space := _enemy.get_world_3d().direct_space_state
	if space == null:
		return
	var base_angle := atan2(_enemy.global_position.z - player.global_position.z, _enemy.global_position.x - player.global_position.x)
	var radius := clampf(_enemy.get_distance_to_player(), 4.0, tactics.cover_search_radius)
	for i in range(maxi(tactics.cover_candidates, 1)):
		var angle := base_angle + TAU * float(i) / float(maxi(tactics.cover_candidates, 1))
		var candidate := player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * radius
		var from := player.global_position + Vector3.UP * eye_height
		var to := candidate + Vector3.UP * eye_height
		var query := PhysicsRayQueryParameters3D.create(from, to, 4)
		query.exclude = [_enemy.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var dir := (candidate - player.global_position).normalized()
		var cover := (hit.get("position", candidate) as Vector3) + dir * 0.6
		_cover_position = cover
		_has_cover = true
		return


func _marker_blocks_player(marker: Node3D, player: Node3D) -> bool:
	var space := _enemy.get_world_3d().direct_space_state
	if space == null:
		return false
	var from := player.global_position + Vector3.UP * eye_height
	var to := marker.global_position + Vector3.UP * 0.6
	var query := PhysicsRayQueryParameters3D.create(from, to, 4)
	query.exclude = [_enemy.get_rid()]
	var hit := space.intersect_ray(query)
	return not hit.is_empty()
