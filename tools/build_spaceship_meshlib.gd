extends SceneTree

# 生成「太空船内部」GridMap 模块库（二战工业风）。
#   Godot --headless --path <项目> --script res://tools/build_spaceship_meshlib.gd
#
# 产出：
#   data/gridmap/spaceship_interior_meshlib.tres
#   scenes/map_kit/spaceship_interior_demo.tscn   （可直接打开/实例化的示例房间）

const OUT_LIB := "res://data/gridmap/spaceship_interior_meshlib.tres"
const OUT_DEMO := "res://scenes/map_kit/spaceship_interior_demo.tscn"
const OUT_PALETTE := "res://scenes/map_kit/spaceship_interior_palette.tscn"

# 格子 2m，图块原点 = 单元格中心
const CELL := 2.0
# 图块以单元格中心建模，这里整体下移 1m，让地板顶面落在格子底面
const Y_OFF := -1.0

enum Mat { OLIVE, OLIVE_DARK, STEEL, BRASS, RUBBER, GLASS, LAMP }

var _materials: Dictionary = {}

# 每个图块：名字 -> { "parts": [[mat, center, size]], "shapes": [[center, size]] }
var _modules: Array = []


func _initialize() -> void:
	_build_materials()
	_build_modules()
	var lib := _build_library()
	var err := ResourceSaver.save(lib, OUT_LIB)
	print("保存 MeshLibrary：", OUT_LIB, " err=", err, " items=", lib.get_item_list().size())

	_save_demo(load(OUT_LIB) as MeshLibrary)
	_save_palette(load(OUT_LIB) as MeshLibrary)
	quit(0 if err == OK else 1)


func _build_materials() -> void:
	# 二战军械风：橄榄绿漆 + 裸露钢材 + 黄铜件 + 橡胶垫
	_materials[Mat.OLIVE] = _mat(Color(0.36, 0.37, 0.24), 0.15, 0.72)
	_materials[Mat.OLIVE_DARK] = _mat(Color(0.19, 0.21, 0.14), 0.1, 0.85)
	_materials[Mat.STEEL] = _mat(Color(0.42, 0.42, 0.43), 0.7, 0.4)
	_materials[Mat.BRASS] = _mat(Color(0.55, 0.44, 0.18), 0.85, 0.34)
	_materials[Mat.RUBBER] = _mat(Color(0.07, 0.07, 0.08), 0.0, 0.95)
	_materials[Mat.GLASS] = _glass()
	_materials[Mat.LAMP] = _lamp()


func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.76, 0.84, 0.22)
	m.metallic = 0.1
	m.roughness = 0.05
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _lamp() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.88, 0.66)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.88, 0.6)
	m.emission_energy_multiplier = 2.5
	return m


# ==================== 模块 ====================
func _build_modules() -> void:
	_modules.clear()
	_modules.append(_floor_plate())
	_modules.append(_wall_panel())
	_modules.append(_wall_window())
	_modules.append(_door_frame())
	_modules.append(_stairs())
	_modules.append(_ceiling_panel())


func _module(name: String, parts: Array, shapes: Array) -> Dictionary:
	return {"name": name, "parts": parts, "shapes": shapes}


func _part(mat: Mat, center: Vector3, size: Vector3) -> Array:
	return [mat, center, size]


func _floor_plate() -> Dictionary:
	var parts: Array = []
	# 主钢板
	parts.append(_part(Mat.OLIVE, Vector3(0, -0.08, 0), Vector3(CELL, 0.16, CELL)))
	# 四边压条
	parts.append(_part(Mat.STEEL, Vector3(-0.95, 0.01, 0), Vector3(0.1, 0.04, CELL)))
	parts.append(_part(Mat.STEEL, Vector3(0.95, 0.01, 0), Vector3(0.1, 0.04, CELL)))
	parts.append(_part(Mat.STEEL, Vector3(0, 0.01, -0.95), Vector3(CELL, 0.04, 0.1)))
	parts.append(_part(Mat.STEEL, Vector3(0, 0.01, 0.95), Vector3(CELL, 0.04, 0.1)))
	# 防滑纹（两条横向橡胶条）
	parts.append(_part(Mat.RUBBER, Vector3(0, 0.005, -0.45), Vector3(1.6, 0.03, 0.12)))
	parts.append(_part(Mat.RUBBER, Vector3(0, 0.005, 0.45), Vector3(1.6, 0.03, 0.12)))
	# 铆钉
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			parts.append(_part(Mat.BRASS, Vector3(x, 0.03, z), Vector3(0.07, 0.05, 0.07)))
	var shapes: Array = [[Vector3(0, -0.08, 0), Vector3(CELL, 0.16, CELL)]]
	return _module("floor_plate", parts, shapes)


func _wall_panel() -> Dictionary:
	var parts: Array = []
	parts.append(_part(Mat.OLIVE, Vector3(0, 1.0, 0), Vector3(CELL, 1.9, 0.14)))
	# 上下压条
	parts.append(_part(Mat.STEEL, Vector3(0, 0.08, 0), Vector3(CELL, 0.16, 0.2)))
	parts.append(_part(Mat.STEEL, Vector3(0, 1.92, 0), Vector3(CELL, 0.16, 0.2)))
	# 竖向加强筋（双面）
	for x in [-0.55, 0.55]:
		parts.append(_part(Mat.OLIVE_DARK, Vector3(x, 1.0, 0.09), Vector3(0.12, 1.8, 0.05)))
		parts.append(_part(Mat.OLIVE_DARK, Vector3(x, 1.0, -0.09), Vector3(0.12, 1.8, 0.05)))
	# 中部横向管线
	parts.append(_part(Mat.STEEL, Vector3(0, 0.62, 0.1), Vector3(1.8, 0.06, 0.06)))
	parts.append(_part(Mat.BRASS, Vector3(0, 1.34, 0.1), Vector3(1.8, 0.04, 0.04)))
	# 铆钉
	for x in [-0.85, 0.85]:
		for y in [0.35, 0.75, 1.15, 1.55]:
			parts.append(_part(Mat.BRASS, Vector3(x, y, 0.09), Vector3(0.06, 0.06, 0.05)))
	var shapes: Array = [[Vector3(0, 1.0, 0), Vector3(CELL, 2.0, 0.2)]]
	return _module("wall_panel", parts, shapes)


func _wall_window() -> Dictionary:
	var parts: Array = []
	# 窗框：下坎 / 上梁 / 两侧立柱
	parts.append(_part(Mat.STEEL, Vector3(0, 0.15, 0), Vector3(CELL, 0.3, 0.22)))
	parts.append(_part(Mat.STEEL, Vector3(0, 1.82, 0), Vector3(CELL, 0.36, 0.22)))
	parts.append(_part(Mat.STEEL, Vector3(-0.86, 1.0, 0), Vector3(0.28, 2.0, 0.22)))
	parts.append(_part(Mat.STEEL, Vector3(0.86, 1.0, 0), Vector3(0.28, 2.0, 0.22)))
	# 中挺
	parts.append(_part(Mat.OLIVE_DARK, Vector3(0, 1.0, 0), Vector3(0.1, 1.36, 0.14)))
	# 玻璃
	parts.append(_part(Mat.GLASS, Vector3(-0.4, 0.99, 0), Vector3(0.68, 1.34, 0.04)))
	parts.append(_part(Mat.GLASS, Vector3(0.4, 0.99, 0), Vector3(0.68, 1.34, 0.04)))
	# 窗台铜条 + 铆钉
	parts.append(_part(Mat.BRASS, Vector3(0, 0.31, 0.13), Vector3(1.6, 0.05, 0.06)))
	for x in [-0.86, 0.86]:
		for y in [0.45, 1.0, 1.55]:
			parts.append(_part(Mat.BRASS, Vector3(x, y, 0.12), Vector3(0.06, 0.06, 0.05)))
	var shapes: Array = [[Vector3(0, 1.0, 0), Vector3(CELL, 2.0, 0.22)]]
	return _module("wall_window", parts, shapes)


func _door_frame() -> Dictionary:
	var parts: Array = []
	# 门柱
	parts.append(_part(Mat.STEEL, Vector3(-0.85, 1.0, 0), Vector3(0.3, 2.0, 0.36)))
	parts.append(_part(Mat.STEEL, Vector3(0.85, 1.0, 0), Vector3(0.3, 2.0, 0.36)))
	# 门楣
	parts.append(_part(Mat.STEEL, Vector3(0, 1.83, 0), Vector3(CELL, 0.34, 0.36)))
	# 门框内衬（橄榄绿）
	parts.append(_part(Mat.OLIVE, Vector3(0, 1.66, 0), Vector3(1.4, 0.06, 0.3)))
	for x in [-0.7, 0.7]:
		parts.append(_part(Mat.OLIVE, Vector3(x, 0.85, 0), Vector3(0.06, 1.7, 0.3)))
	# 门槛铜条
	parts.append(_part(Mat.BRASS, Vector3(0, 0.03, 0), Vector3(1.4, 0.06, 0.42)))
	# 铆钉
	for x in [-0.85, 0.85]:
		for y in [0.3, 0.9, 1.5]:
			parts.append(_part(Mat.BRASS, Vector3(x, y, 0.2), Vector3(0.06, 0.06, 0.05)))
			parts.append(_part(Mat.BRASS, Vector3(x, y, -0.2), Vector3(0.06, 0.06, 0.05)))
	# 碰撞：门柱 + 门楣，中间留出可通行洞口
	var shapes: Array = [
		[Vector3(-0.85, 1.0, 0), Vector3(0.3, 2.0, 0.36)],
		[Vector3(0.85, 1.0, 0), Vector3(0.3, 2.0, 0.36)],
		[Vector3(0, 1.83, 0), Vector3(CELL, 0.34, 0.36)],
	]
	return _module("door_frame", parts, shapes)


func _stairs() -> Dictionary:
	var parts: Array = []
	var shapes: Array = []
	var steps := 4
	var step_h := CELL / float(steps)   # 0.5
	var step_d := CELL / float(steps)   # 0.5
	for i in range(steps):
		var h := step_h * float(i + 1)
		var z := -CELL * 0.5 + step_d * float(i) + step_d * 0.5
		parts.append(_part(Mat.OLIVE, Vector3(0, h * 0.5, z), Vector3(CELL, h, step_d)))
		# 踏面钢条
		parts.append(_part(Mat.STEEL, Vector3(0, h - 0.02, z), Vector3(CELL, 0.04, step_d * 0.9)))
		# 防滑条
		parts.append(_part(Mat.RUBBER, Vector3(0, h + 0.01, z), Vector3(CELL * 0.86, 0.03, 0.1)))
		shapes.append([Vector3(0, h * 0.5, z), Vector3(CELL, h, step_d)])
	# 两侧扶手立柱（不挡路，放在台阶外侧）
	for x in [-0.94, 0.94]:
		parts.append(_part(Mat.STEEL, Vector3(x, 1.0, -0.5), Vector3(0.1, 2.0, 0.1)))
		parts.append(_part(Mat.STEEL, Vector3(x, 2.0, 0.0), Vector3(0.1, 0.08, CELL)))
	return _module("stairs", parts, shapes)


func _ceiling_panel() -> Dictionary:
	var parts: Array = []
	parts.append(_part(Mat.OLIVE_DARK, Vector3(0, 0.06, 0), Vector3(CELL, 0.12, CELL)))
	parts.append(_part(Mat.STEEL, Vector3(0, 0.02, -0.95), Vector3(CELL, 0.04, 0.1)))
	parts.append(_part(Mat.STEEL, Vector3(0, 0.02, 0.95), Vector3(CELL, 0.04, 0.1)))
	# 嵌入式灯
	parts.append(_part(Mat.LAMP, Vector3(0, 0.005, 0), Vector3(0.5, 0.02, 0.5)))
	parts.append(_part(Mat.STEEL, Vector3(0, 0.012, 0), Vector3(0.62, 0.02, 0.62)))
	var shapes: Array = [[Vector3(0, 0.06, 0), Vector3(CELL, 0.12, CELL)]]
	return _module("ceiling_panel", parts, shapes)


# ==================== 网格合成 ====================
func _build_library() -> MeshLibrary:
	var lib := MeshLibrary.new()
	for i in range(_modules.size()):
		var mod: Dictionary = _modules[i]
		lib.create_item(i)
		lib.set_item_name(i, String(mod["name"]))
		lib.set_item_mesh(i, _build_mesh(mod["parts"]))
		var shapes: Array = []
		for s in mod["shapes"]:
			var box := BoxShape3D.new()
			box.size = s[1]
			shapes.append(box)
			shapes.append(Transform3D(Basis.IDENTITY, s[0] + Vector3(0, Y_OFF, 0)))
		lib.set_item_shapes(i, shapes)
	return lib


func _build_mesh(parts: Array) -> ArrayMesh:
	# 按材质分组累积三角形
	var buckets: Dictionary = {}
	for p in parts:
		var mat: int = p[0]
		if not buckets.has(mat):
			buckets[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		_append_box(buckets[mat], p[1] + Vector3(0, Y_OFF, 0), p[2])

	var mesh := ArrayMesh.new()
	for mat in buckets.keys():
		var b: Dictionary = buckets[mat]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b["v"]
		arrays[Mesh.ARRAY_NORMAL] = b["n"]
		arrays[Mesh.ARRAY_INDEX] = b["i"]
		var idx := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(idx, _materials[mat])
	return mesh


func _append_box(b: Dictionary, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var idx: PackedInt32Array = b["i"]
	# 6 个面：法线 + 4 个角（按逆时针）
	var faces := [
		[Vector3(1, 0, 0), [Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)]],
		[Vector3(-1, 0, 0), [Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, -1)]],
		[Vector3(0, 1, 0), [Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1)]],
		[Vector3(0, -1, 0), [Vector3(-1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1)]],
		[Vector3(0, 0, 1), [Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]],
		[Vector3(0, 0, -1), [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)]],
	]
	for f in faces:
		var normal: Vector3 = f[0]
		var corners: Array = f[1]
		var base := verts.size()
		for c in corners:
			verts.append(center + Vector3(c.x * h.x, c.y * h.y, c.z * h.z))
			norms.append(normal)
		idx.append(base + 0)
		idx.append(base + 1)
		idx.append(base + 2)
		idx.append(base + 0)
		idx.append(base + 2)
		idx.append(base + 3)
	b["v"] = verts
	b["n"] = norms
	b["i"] = idx


# ==================== 示例房间 ====================
func _save_demo(lib: MeshLibrary) -> void:
	var root := Node3D.new()
	root.name = "SpaceshipInteriorDemo"

	var grid := GridMap.new()
	grid.name = "GridMap"
	grid.mesh_library = lib
	grid.cell_size = Vector3(CELL, CELL, CELL)
	grid.collision_layer = 4
	grid.collision_mask = 4
	root.add_child(grid)
	grid.owner = root

	var FLOOR := 0
	var WALL := 1
	var WINDOW := 2
	var DOOR := 3
	var STAIR := 4
	var CEIL := 5

	var room := 6
	for x in range(room):
		for z in range(room):
			grid.set_cell_item(Vector3i(x, 0, z), FLOOR)
			grid.set_cell_item(Vector3i(x, 1, z), CEIL)

	# 四周墙（y=1 层）
	for x in range(room):
		for z in range(room):
			var edge := x == 0 or x == room - 1 or z == 0 or z == room - 1
			if not edge:
				continue
			var item := WALL
			# 北墙中间做落地窗
			if z == 0 and x >= 2 and x <= 3:
				item = WINDOW
			# 南墙中间开门
			if z == room - 1 and x == 2:
				item = DOOR
			grid.set_cell_item(Vector3i(x, 0, z), item)

	# 靠东墙放一段楼梯（y=0 抬起）
	grid.set_cell_item(Vector3i(room - 2, 0, 3), STAIR)

	# 舱内照明（GridMap 图块里放不了灯，示例场景补两盏）
	for light_pos in [Vector3(3.0, 7.4, 3.0), Vector3(7.0, 7.4, 3.0), Vector3(5.0, 7.4, 8.0)]:
		var lamp := OmniLight3D.new()
		lamp.name = "CeilingLamp"
		lamp.position = light_pos
		lamp.light_color = Color(1.0, 0.92, 0.78)
		lamp.light_energy = 2.6
		lamp.omni_range = 13.0
		root.add_child(lamp)
		lamp.owner = root

	var err := ResourceSaver.save(_pack(root), OUT_DEMO)
	print("保存示例房间：", OUT_DEMO, " err=", err, " cells=", grid.get_used_cells().size())
	root.free()


func _pack(root: Node) -> PackedScene:
	var packed := PackedScene.new()
	packed.pack(root)
	return packed


# 调色板：把 6 个模块排成一行，方便直接在编辑器里预览
func _save_palette(lib: MeshLibrary) -> void:
	var root := Node3D.new()
	root.name = "SpaceshipInteriorPalette"
	var index := 0
	for item_id in lib.get_item_list():
		var mi := MeshInstance3D.new()
		mi.name = String(lib.get_item_name(item_id))
		mi.mesh = lib.get_item_mesh(item_id)
		mi.position = Vector3(float(index) * 2.6, 0.0, 0.0)
		root.add_child(mi)
		mi.owner = root
		index += 1
	var err := ResourceSaver.save(_pack(root), OUT_PALETTE)
	print("保存调色板：", OUT_PALETTE, " err=", err, " items=", index)
	root.free()
