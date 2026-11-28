extends Node

# 生活区白模验证：节点数量、导航连通性、撤离点/刷怪点位置。
# 作为临时主场景运行：
#   Godot --headless --path . res://tools/mapgen/validate_life.tscn

var _ok := 0
var _bad := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_ok += 1
		print("  [OK] ", msg)
	else:
		_bad += 1
		print("  [FAIL] ", msg)


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var life := get_node_or_null("Life")
	_check(life != null, "生活区场景已实例化")
	if life == null:
		_finish()
		return

	var containers := get_tree().get_nodes_in_group("loot_container")
	var spawns := get_tree().get_nodes_in_group("enemy_spawn")
	var patrols := get_tree().get_nodes_in_group("enemy_patrol")
	var covers := get_tree().get_nodes_in_group("enemy_cover")
	var extracts := get_tree().get_nodes_in_group("extraction_zone")
	var doors := get_tree().get_nodes_in_group("interactable")
	print("容器=", containers.size(), " 刷怪=", spawns.size(), " 巡逻=", patrols.size(),
		" 掩体=", covers.size(), " 撤离=", extracts.size(), " 交互=", doors.size())
	_check(containers.size() >= 12, "物资容器 ≥ 12")
	_check(spawns.size() >= 8, "刷怪点 ≥ 8")
	_check(patrols.size() >= 5, "巡逻点 ≥ 5")
	_check(covers.size() >= 6, "掩体点 ≥ 6")
	_check(extracts.size() == 2, "撤离点 = 2")

	var blocked := 0
	for m in spawns:
		if _blocked_at(life, (m as Node3D).global_position + Vector3.UP * 0.9):
			blocked += 1
			print("  [WARN] 刷怪点被几何体占用: ", m.name)
	_check(blocked == 0, "刷怪点未卡在墙体/道具里")
	var blocked_patrol := 0
	for p in patrols:
		if _blocked_at(life, (p as Node3D).global_position + Vector3.UP * 0.9):
			blocked_patrol += 1
			print("  [WARN] 巡逻点被几何体占用: ", p.name)
	_check(blocked_patrol == 0, "巡逻点未卡在墙体/道具里")

	var region := life.get_node_or_null("Map/NavigationRegion3D") as NavigationRegion3D
	_check(region != null, "存在 NavigationRegion3D")
	if region == null or region.navigation_mesh == null:
		_finish()
		return
	var nav := region.navigation_mesh
	print("导航多边形=", nav.get_polygon_count(), " 顶点=", nav.get_vertices().size())
	_check(nav.get_polygon_count() > 200, "导航网格已烘焙")

	var map_rid := region.get_navigation_map()
	var from := Vector3(-24, 0.05, 17)
	var closest := NavigationServer3D.map_get_closest_point(map_rid, from)
	var spawn_off := Vector2(closest.x - from.x, closest.z - from.z).length()
	print("出生点离导航面 ", snappedf(spawn_off, 0.01), " m")
	_check(spawn_off < 1.0, "出生点在/靠近导航面")

	var points := {
		"广场": Vector3(0, 0.05, 6),
		"食堂": Vector3(-8, 0.05, -14),
		"诊所": Vector3(6, 0.05, -14),
		"宿舍A": Vector3(-22, 0.05, -6),
		"健身室": Vector3(18, 0.05, -6),
		"休息室": Vector3(18, 0.05, 4),
		"温室": Vector3(10, 0.05, 16),
		"洗衣房": Vector3(0, 0.05, 16),
		"东服务走廊": Vector3(26, 0.05, 4),
		"货运渡口": Vector3(23, 0.05, 18),
		"西北气闸": Vector3(-22, 0.05, -16),
		"厨房夹层": Vector3(-11, 2.45, -19),
	}
	for label in points.keys():
		var to: Vector3 = points[label]
		var path := NavigationServer3D.map_get_path(map_rid, from, to, true)
		var last := path[path.size() - 1] if not path.is_empty() else Vector3.ZERO
		var err := last.distance_to(to)
		var good := path.size() >= 2 and err < 2.0
		_check(good, "%s 可达（路径 %d 点，误差 %.2fm）" % [label, path.size(), err])

	# D 区必须不可达（封条门）
	var dpath := NavigationServer3D.map_get_path(map_rid, from, Vector3(20, 0.05, -16), true)
	var d_end := dpath[dpath.size() - 1] if not dpath.is_empty() else Vector3.ZERO
	_check(dpath.is_empty() or d_end.distance_to(Vector3(20, 0.05, -16)) > 4.0, "D 区封闭（导航不可达）")

	# 撤离点位置在各自房间
	for e in extracts:
		var pos: Vector3 = (e as Node3D).global_position
		print("撤离点 ", e.name, " @ ", pos)
	_check(extracts.size() == 2, "两个撤离点存在")

	_finish()


func _finish() -> void:
	print("==== 验证结束：OK %d / FAIL %d ====" % [_ok, _bad])
	get_tree().quit(0 if _bad == 0 else 1)


func _blocked_at(root: Node3D, pos: Vector3) -> bool:
	var space := root.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), pos)
	q.collision_mask = 4
	return not space.intersect_shape(q, 1).is_empty()
