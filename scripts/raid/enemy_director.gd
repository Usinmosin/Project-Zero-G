class_name EnemyDirector
extends Node

# 模块化 AI 导演：只负责“什么时候补人/补多少”，不碰敌人状态机。
# 敌人阵容仍来自 MapData.enemy_roster_ids / enemy_scene。
# 以后加波次/压力曲线/事件，只需要扩展这个 Node。

signal wave_spawned(count: int)
signal pressure_changed(alive: int, maximum: int)

@export var enabled: bool = true
@export var min_alive: int = 2
@export var max_alive: int = 6
@export var wave_size: int = 2
@export var reinforcement_interval: float = 12.0
@export var min_spawn_distance: float = 12.0

const DEFAULT_ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")

var _cooldown: float = 0.0
var _container: Node3D = null
var _roster: Array[EnemyData] = []
var _enemy_scene: PackedScene = DEFAULT_ENEMY_SCENE
var _map: MapData = null


func _ready() -> void:
	_map = GameState.current_map
	_container = get_tree().get_first_node_in_group("enemy_container")
	if _container == null:
		_container = get_tree().current_scene
	_resolve_roster()
	_cooldown = reinforcement_interval


func _process(delta: float) -> void:
	if not enabled:
		return
	var session = get_tree().get_first_node_in_group("raid_session")
	if session != null and session.has_method("is_ended") and session.is_ended():
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var alive := _alive_count()
	if alive >= min_alive or _cooldown > 0.0:
		return
	var room := maxi(max_alive - alive, 0)
	var count := mini(wave_size, room)
	if count <= 0:
		return
	var spawned := _spawn_wave(count)
	if spawned > 0:
		_cooldown = reinforcement_interval
		wave_spawned.emit(spawned)
		pressure_changed.emit(_alive_count(), max_alive)


func _resolve_roster() -> void:
	_roster.clear()
	if _map != null:
		if _map.enemy_scene != null:
			_enemy_scene = _map.enemy_scene
		for enemy_id in _map.enemy_roster_ids:
			var data := ContentRegistry.get_enemy(enemy_id)
			if data != null:
				_roster.append(data)
		if _roster.is_empty():
			for data in _map.enemy_roster:
				if data != null:
					_roster.append(data)
	if _roster.is_empty():
		_roster = [
			load("res://data/enemies/melee_scav.tres"),
			load("res://data/enemies/ranged_scav_rifle.tres"),
			load("res://data/enemies/ranged_scav_pistol.tres"),
		]


func _alive_count() -> int:
	var total := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e.is_dead():
			total += 1
	return total


func _spawn_wave(count: int) -> int:
	var markers := _usable_markers()
	if markers.is_empty():
		return 0
	var player = get_tree().get_first_node_in_group("player")
	var spawned := 0
	for i in range(count):
		var marker = markers[i % markers.size()]
		var data: EnemyData = _roster.pick_random() as EnemyData if not _roster.is_empty() else null
		var enemy = _enemy_scene.instantiate()
		if data != null:
			enemy.enemy_data = data
		_container.add_child(enemy)
		enemy.global_position = (marker as Node3D).global_position
		spawned += 1
	return spawned


func _usable_markers() -> Array:
	var out: Array = []
	var player = get_tree().get_first_node_in_group("player")
	for marker in get_tree().get_nodes_in_group("enemy_spawn"):
		if not (marker is Node3D):
			continue
		var min_d := min_spawn_distance
		if _map != null:
			min_d = _map.min_spawn_distance
		if player != null and marker.global_position.distance_to(player.global_position) < min_d:
			continue
		out.append(marker)
	if out.is_empty():
		out = get_tree().get_nodes_in_group("enemy_spawn")
	return out