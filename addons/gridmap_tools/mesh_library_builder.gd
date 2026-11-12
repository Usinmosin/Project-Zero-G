extends RefCounted

# ==================== MeshLibrary 生成器 ====================
# 约定：
#   1. 调色板场景是一个 Node3D，下面每个 MeshInstance3D 都会成为一个 GridMap 图块
#   2. 图块原点 = GridMap 单元格中心，所以网格最好以原点为中心建模
#   3. 没有显式 CollisionShape3D 子节点时，按网格 AABB 自动生成一个 BoxShape3D
# 编辑器插件和命令行工具共用这里的逻辑。

const DEFAULT_PALETTE := "res://scenes/map_kit/space_station_palette.tscn"
const DEFAULT_OUTPUT := "res://data/gridmap/space_station_meshlib.tres"


static func build_from_scene(scene_path: String, output_path: String) -> Array:
	var log_lines: Array = []
	var packed := load(scene_path) as PackedScene
	if packed == null:
		log_lines.append("✗ 无法加载调色板场景：" + scene_path)
		return log_lines

	var root := packed.instantiate()
	if root == null:
		log_lines.append("✗ 场景实例化失败")
		return log_lines

	var lib := MeshLibrary.new()
	var counter: Array = [0]
	_collect(root, Transform3D.IDENTITY, lib, counter, log_lines)
	root.free()

	if counter[0] == 0:
		log_lines.append("✗ 场景里没有可用的 MeshInstance3D")
		return log_lines

	var out_dir := output_path.get_base_dir()
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	var err := ResourceSaver.save(lib, output_path)
	if err != OK:
		log_lines.append("✗ 保存失败：%s（错误码 %d）" % [output_path, err])
	else:
		log_lines.append("✓ 已生成 %d 个图块：%s" % [counter[0], output_path])
	return log_lines


static func _collect(node: Node, parent_xform: Transform3D, lib: MeshLibrary, counter: Array, log_lines: Array) -> void:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var item_id := lib.get_last_unused_item_id()
			lib.create_item(item_id)
			lib.set_item_name(item_id, String(mi.name))
			lib.set_item_mesh(item_id, mi.mesh)
			lib.set_item_mesh_transform(item_id, xform)

			# 图块碰撞：优先用显式 CollisionShape3D，否则按 AABB 生成。
			# Godot 4.7 的 set_item_shapes 接受 [Shape3D, Transform3D, Shape3D, Transform3D...] 交错数组，
			# 且必须传普通 Array（传 Array[Shape3D] 会触发引擎崩溃）。
			var shapes: Array = []
			for child in mi.get_children():
				if child is CollisionShape3D:
					var cs := child as CollisionShape3D
					if cs.shape != null:
						shapes.append(cs.shape)
						shapes.append(xform * cs.transform)

			if shapes.is_empty():
				var aabb: AABB = mi.mesh.get_aabb()
				if aabb.size.length() > 0.001:
					var box := BoxShape3D.new()
					box.size = aabb.size
					shapes.append(box)
					var center := xform * aabb.get_center()
					shapes.append(Transform3D(xform.basis, center))

			if not shapes.is_empty():
				lib.set_item_shapes(item_id, shapes)

			counter[0] += 1
			log_lines.append("  · %s（%s）" % [mi.name, mi.mesh.get_class()])

	for child in node.get_children():
		_collect(child, xform, lib, counter, log_lines)
