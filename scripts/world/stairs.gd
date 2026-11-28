class_name ModularStairs
extends StaticBody3D

# 可复用楼梯模块：默认是**金属镂空踏步**（台阶之间透空，能看见钢梁），
# 视觉台阶 + 平滑坡道碰撞（CharacterBody3D 可以直接走上去）。
# 原点在楼梯最底一级的地面中心，楼梯沿 +Z 上升；后面的墙由 wall_material 决定。
# 也需要实心木/钢踏步时把 open_riser 关掉即可。

enum Style { WOOD_CONCRETE, RUST_METAL }

const KIT_PATH := "res://data/materials/kit/"

@export var steps: int = 12                 # 级数
@export var rise: float = 0.18              # 每级高度（米）
@export var run: float = 0.30               # 每级进深（米）
@export var width: float = 1.4              # 梯宽（米）
@export var style: Style = Style.RUST_METAL
@export var open_riser: bool = true         # true = 镂空踏步（能看见台阶之间）
@export var railings: bool = true           # 扶手
@export var wall_sides: int = 0              # 0 无 / 1 左 / 2 右 / 3 两侧（贴墙走时只开一侧）
@export var back_wall: bool = true          # 顶部背景墙
@export var landing: bool = true            # 顶部平台
@export var landing_depth: float = 2.0
@export var label_text: String = ""

@export_group("材质覆盖（留空用风格预设）")
@export var step_material: Material
@export var side_material: Material
@export var wall_material: Material
@export var rail_material: Material

var _step_mat: Material
var _side_mat: Material
var _wall_mat: Material
var _rail_mat: Material


func _ready() -> void:
	if get_child_count() > 0:
		return  # 已烘焙成场景节点，不再重复生成
	collision_layer = 4     # World
	collision_mask = 0
	_resolve_materials()
	_build()


func _resolve_materials() -> void:
	if style == Style.RUST_METAL:
		_step_mat = step_material if step_material != null else load(KIT_PATH + "grate_tread.tres") as Material
		_side_mat = side_material if side_material != null else load(KIT_PATH + "rust_wall.tres") as Material
		_wall_mat = wall_material if wall_material != null else load(KIT_PATH + "rust_wall.tres") as Material
		_rail_mat = rail_material if rail_material != null else load(KIT_PATH + "metal_tread.tres") as Material
	else:
		_step_mat = step_material if step_material != null else load(KIT_PATH + "wood_plank.tres") as Material
		_side_mat = side_material if side_material != null else load(KIT_PATH + "wood_plank.tres") as Material
		_wall_mat = wall_material if wall_material != null else load(KIT_PATH + "concrete_wall.tres") as Material
		_rail_mat = rail_material if rail_material != null else load(KIT_PATH + "rust_wall.tres") as Material


func _build() -> void:
	var count := maxi(steps, 1)
	var total_run := float(count) * run
	var total_rise := float(count) * rise
	var slope := atan2(total_rise, total_run)
	var length := sqrt(total_run * total_run + total_rise * total_rise)

	_build_steps(count)
	_build_ramp(total_run, total_rise, slope, length)
	if landing:
		_build_landing(total_run, total_rise)
	if wall_sides != 0:
		_build_side_walls(total_run, total_rise)
	if back_wall:
		_build_back_wall(total_run, total_rise)
	if railings:
		_build_railings(total_run, total_rise, slope, length)
	_build_stringers(total_run, total_rise, slope, length)
	if label_text != "":
		_build_label(total_run, total_rise)


# ---------- 踏步 ----------
func _build_steps(count: int) -> void:
	for i in range(count):
		var top := float(i + 1) * rise
		var z := float(i) * run + run * 0.5
		if open_riser:
			_build_open_step(i, top, z)
		else:
			_add_box_mesh("Step%02d" % i, Vector3(width, rise, run), Vector3(0.0, top - rise * 0.5, z), _step_mat)


func _build_open_step(index: int, top: float, z: float) -> void:
	var tread_depth := run * 0.82
	# 踏板
	_add_box_mesh("Tread%02d" % index, Vector3(width, 0.05, tread_depth),
		Vector3(0.0, top - 0.025, z), _step_mat)
	# 踏板下的横梁 + 两侧托板：镂空处能看见这些钢梁
	_add_box_mesh("Beam%02d" % index, Vector3(width - 0.06, 0.05, 0.07),
		Vector3(0.0, top - 0.085, z), _side_mat)
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var tag := "L" if side < 0.0 else "R"
		_add_box_mesh("Bracket%02d%s" % [index, tag], Vector3(0.07, 0.12, tread_depth),
			Vector3(side * (width * 0.5 - 0.045), top - 0.10, z), _side_mat)


# ---------- 碰撞 ----------
func _build_ramp(total_run: float, total_rise: float, slope: float, length: float) -> void:
	var thickness := 0.25
	var normal := Vector3(0.0, cos(slope), -sin(slope))
	var mid := Vector3(0.0, total_rise * 0.5, total_run * 0.5) - normal * (thickness * 0.5)
	_add_box_collider(Vector3(width, thickness, length), mid, -slope)


func _build_landing(total_run: float, total_rise: float) -> void:
	var depth := maxf(landing_depth, 0.6)
	var w := width + 0.4
	var center := Vector3(0.0, total_rise - 0.1, total_run + depth * 0.5)
	_add_box_mesh("Landing", Vector3(w, 0.2, depth), center, _step_mat)
	_add_box_collider(Vector3(w, 0.2, depth), center)


# ---------- 墙 ----------
func _build_side_walls(total_run: float, total_rise: float) -> void:
	var length := total_run + (maxf(landing_depth, 0.6) if landing else 0.0)
	var height := total_rise + 2.2
	var center_z := length * 0.5
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var mask := 1 if side < 0.0 else 2
		if (wall_sides & mask) == 0:
			continue
		var x := side * (width * 0.5 + 0.12)
		var pos := Vector3(x, height * 0.5, center_z)
		_add_box_mesh("Wall%s" % ("L" if side < 0.0 else "R"), Vector3(0.12, height, length), pos, _wall_mat)
		_add_box_collider(Vector3(0.12, height, length), pos)


# 背景墙：楼梯尽头那面墙（截图里木板/锈板的位置）
func _build_back_wall(total_run: float, total_rise: float) -> void:
	var depth := maxf(landing_depth, 0.6) if landing else 0.0
	var height := total_rise + 2.2
	var z := total_run + depth + 0.06
	var w := width + (0.5 if wall_sides != 0 else 0.24)
	_add_box_mesh("BackWall", Vector3(w, height, 0.12), Vector3(0.0, height * 0.5, z), _wall_mat)
	_add_box_collider(Vector3(w, height, 0.12), Vector3(0.0, height * 0.5, z))


# ---------- 扶手 / 侧梁 ----------
func _build_railings(total_run: float, total_rise: float, slope: float, length: float) -> void:
	var rail_height := 0.95
	var normal := Vector3(0.0, cos(slope), -sin(slope))
	var rail_center := Vector3(0.0, total_rise * 0.5, total_run * 0.5) + normal * rail_height
	var post_count := maxi(2, steps / 4)
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var x := side * (width * 0.5 - 0.05)
		var tag := "L" if side < 0.0 else "R"
		_add_box_mesh("Rail%s" % tag, Vector3(0.05, 0.07, length),
			Vector3(x, rail_center.y, rail_center.z), _rail_mat, -slope)
		for i in range(post_count + 1):
			var t := float(i) / float(post_count)
			var pz := t * total_run
			var py := t * total_rise
			_add_box_mesh("Post%s%02d" % [tag, i], Vector3(0.06, rail_height, 0.06),
				Vector3(x, py + rail_height * 0.5, pz), _rail_mat)
		if landing:
			var depth := maxf(landing_depth, 0.6)
			_add_box_mesh("LandingRail%s" % tag, Vector3(0.05, 0.07, depth),
				Vector3(x, total_rise + rail_height, total_run + depth * 0.5), _rail_mat)


func _build_stringers(total_run: float, total_rise: float, slope: float, length: float) -> void:
	var normal := Vector3(0.0, cos(slope), -sin(slope))
	var center := Vector3(0.0, total_rise * 0.5, total_run * 0.5) - normal * 0.32
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var x := side * (width * 0.5 - 0.03)
		_add_box_mesh("Stringer%s" % ("L" if side < 0.0 else "R"), Vector3(0.08, 0.32, length),
			Vector3(x, center.y, center.z), _side_mat, -slope)


func _build_label(total_run: float, total_rise: float) -> void:
	var label := Label3D.new()
	label.name = "Title"
	label.text = label_text
	label.font_size = 34
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0038
	label.modulate = Color(0.96, 0.94, 0.88)
	label.position = Vector3(0.0, total_rise + 1.9, total_run + 0.8)
	add_child(label)


func _add_box_mesh(node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_x: float = 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	if mat != null:
		mesh.material_override = mat
	mesh.position = pos
	mesh.rotation.x = rot_x
	add_child(mesh)
	return mesh


func _add_box_collider(size: Vector3, pos: Vector3, rot_x: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = pos
	collider.rotation.x = rot_x
	add_child(collider)
