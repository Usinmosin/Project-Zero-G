extends Node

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
	var depot := get_node_or_null("Depot")
	_check(depot != null, "仓库区场景已实例化")
	if depot == null:
		_finish()
		return

	var containers := get_tree().get_nodes_in_group("loot_container")
	var spawns := get_tree().get_nodes_in_group("enemy_spawn")
	var patrols := get_tree().get_nodes_in_group("enemy_patrol")
	var covers := get_tree().get_nodes_in_group("enemy_cover")
	var extracts := get_tree().get_nodes_in_group("extraction_zone")
	var fixed := get_tree().get_nodes_in_group("enemy")
	print("容器=", containers.size(), " 刷怪=", spawns.size(), " 巡逻=", patrols.size(),
		" 掩体=", covers.size(), " 撤离=", extracts.size(), " 敌人(含固定)=", fixed.size())
	_check(containers.size() >= 22, "物资容器 ≥ 22")
	_check(spawns.size() >= 12, "刷怪点 ≥ 12")
	_check(patrols.size() >= 8, "巡逻点 ≥ 8")
	_check(covers.size() >= 10, "掩体点 ≥ 10")
	_check(extracts.size() == 2, "撤离点 = 2")
	_check(fixed.size() >= 1, "固定炮塔存在")

	var blocked := 0
	for m in spawns:
		if _blocked_at(depot, (m as Node3D).global_position + Vector3.UP * 0.9):
			blocked += 1
			print("  [WARN] 刷怪点被几何体占用: ", m.name)
	_check(blocked == 0, "刷怪点未卡在墙体/道具里")
	var blocked_patrol := 0
	for p in patrols:
		if _blocked_at(depot, (p as Node3D).global_position + Vector3.UP * 0.9):
			blocked_patrol += 1
			print("  [WARN] 巡逻点被几何体占用: ", p.name)
	_check(blocked_patrol == 0, "巡逻点未卡在墙体/道具里")

	var region := depot.get_node_or_null("Map/NavigationRegion3D") as NavigationRegion3D
	_check(region != null, "存在 NavigationRegion3D")
	if region == null or region.navigation_mesh == null:
		_finish()
		return
	var nav := region.navigation_mesh
	print("导航多边形=", nav.get_polygon_count(), " 顶点=", nav.get_vertices().size())
	_check(nav.get_polygon_count() > 300, "导航网格已烘焙")

	var map_rid := region.get_navigation_map()
	var from := Vector3(-34, 0.05, 18)
	var closest := NavigationServer3D.map_get_closest_point(map_rid, from)
	var off := Vector2(closest.x - from.x, closest.z - from.z).length()
	print("出生点离导航面 ", snappedf(off, 0.01), " m")
	_check(off < 1.0, "出生点在/靠近导航面")

	var points := {
		"保税仓西区": Vector3(-30, 0.05, 0),
		"海关": Vector3(-28, 0.05, -22),
		"集装箱场": Vector3(0, 0.05, 0),
		"保税仓北区": Vector3(0, 0.05, -16),
		"冷库": Vector3(26, 0.05, 4),
		"维修/发电": Vector3(28, 0.05, 22),
		"南装卸廊": Vector3(0, 0.05, 22),
		"撤离A": Vector3(-36, 0.05, -24),
		"撤离B": Vector3(34, 0.05, 24),
		"货柜场猫道": Vector3(0, 3.0, -7),
		"保税仓夹层": Vector3(-8, 3.0, -23),
		"保税笼": Vector3(29, 0.05, -23),
	}
	for label in points.keys():
		var to: Vector3 = points[label]
		var path := NavigationServer3D.map_get_path(map_rid, from, to, true)
		var last := path[path.size() - 1] if not path.is_empty() else Vector3.ZERO
		var err := last.distance_to(to)
		var ok := path.size() >= 2 and err < 2.0
		_check(ok, "%s 可达（路径 %d 点，误差 %.2fm）" % [label, path.size(), err])

	_finish()


func _finish() -> void:
	print("==== 仓库区验证：OK %d / FAIL %d ====" % [_ok, _bad])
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
