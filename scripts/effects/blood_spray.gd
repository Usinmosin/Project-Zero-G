extends Node3D

# 一次命中血雾：A 的贴图血滴（4x4 图集）+ C 的程序化表面血点。
# 粒子在空中，血斑/血点粘在命中点附近的地面或墙面。

const BLOOD_DECAL_SCENE := preload("res://scenes/effects/blood_decal.tscn")
const MAX_DECALS := 36
const WORLD_COLLISION_LAYER := 4  # 地图世界碰撞层的位掩码

@onready var _droplets: GPUParticles3D = $Droplets

var _color: Color = Color(0.55, 0.02, 0.02, 1.0)
var _direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	add_to_group("blood_fx")


func setup(amount: int, direction: Vector3, color: Color) -> void:
	_color = color
	_direction = direction.normalized()
	if _direction.length() < 0.01:
		_direction = Vector3.FORWARD

	# 贴图血滴：比纯圆点更有形状；数量仍由 EnemyData.blood_amount 控制
	var count := clampi(int(round(float(amount) * 2.8)), 26, 80)
	_droplets.amount = count
	_droplets.process_material = _make_particle_material(count)
	_droplets.restart()
	_droplets.emitting = true

	_spawn_surface_blood(count)
	_free_later()


func _make_particle_material(count: int) -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = (_direction + Vector3.UP * 0.28).normalized()
	material.spread = 42.0
	material.initial_velocity_min = 3.8
	material.initial_velocity_max = 8.2
	material.gravity = Vector3(0, -16.0, 0)
	material.scale_min = 0.25
	material.scale_max = 0.6
	material.color = _color
	material.angle_min = -180.0
	material.angle_max = 180.0
	# 血量越多，粒子整体稍大一点
	var power := clampf(float(count) / 30.0, 0.75, 1.35)
	material.scale_min *= power
	material.scale_max *= power
	return material


func _spawn_surface_blood(count: int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if get_tree().get_nodes_in_group("blood_decals").size() >= MAX_DECALS:
		return

	var size := clampf(0.9 + float(count) * 0.018, 1.0, 1.55)
	var spots := clampi(3 + int(round(float(count) / 8.0)), 4, 8)
	var floor_hit := _raycast(global_position + Vector3.UP * 0.15, global_position + Vector3.DOWN * 4.0)
	if not floor_hit.is_empty():
		_spawn_decal(scene, floor_hit["position"], floor_hit["normal"], size, spots)

	# 墙/掩体：只在不与地面重复时生成
	var back := -_direction
	var wall_hit := _raycast(global_position + back * 0.04, global_position + back * 2.8)
	if not wall_hit.is_empty():
		var normal: Vector3 = wall_hit["normal"]
		if absf(normal.dot(Vector3.UP)) < 0.75:
			_spawn_decal(scene, wall_hit["position"], normal, size * 0.8, int(round(float(spots) / 2.0)))


func _raycast(from: Vector3, to: Vector3) -> Dictionary:
	var world := get_world_3d()
	if world == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_COLLISION_LAYER)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return world.direct_space_state.intersect_ray(query)


func _spawn_decal(scene: Node, position: Vector3, normal: Vector3, size: float, spots: int) -> void:
	var decal := BLOOD_DECAL_SCENE.instantiate()
	scene.add_child(decal)
	decal.setup(position, normal, size, _color, spots)


func _free_later() -> void:
	await get_tree().create_timer(_droplets.lifetime + 0.6).timeout
	if is_instance_valid(self):
		queue_free()
