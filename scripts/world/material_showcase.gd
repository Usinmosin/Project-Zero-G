class_name MaterialShowcase
extends Node3D

# 材质展示区：两套正式材质（Doom 科技基地 / Doom 毒废料）+ 一个集装箱材质。
# 只用来「看材质」，不生成碰撞、不进敌人容器，放在灰模地图的空地上。
# 改颜色/材质只改下面的 SETS / CONTAINER。

const BOOTH_W := 2.8
const BOOTH_D := 2.8
const BOOTH_H := 2.75
const PITCH := 3.6
const BASE_Y := 0.20   # 展台顶面高度，展位都坐在上面

const SETS := [
	{
		"id": "doom_base",
		"title": "A · Doom 科技基地",
		"desc": "棕锈钢板 / 灰棕方格地 / 深灰顶板",
		"light": Color(1.0, 0.84, 0.66),
		"energy": 2.6,
	},
	{
		"id": "doom_toxic",
		"title": "D · Doom 毒废料",
		"desc": "毒绿涂装 / 污渍水泥地 / 脏顶板",
		"light": Color(0.88, 1.0, 0.78),
		"energy": 2.4,
	},
]

const CONTAINER_TITLE := "集装箱 · 橙锈波纹铁"
const CONTAINER_DESC := "原 B 套墙材质，已用于货柜箱体"


func _ready() -> void:
	if get_child_count() > 0:
		return  # 已烘焙成场景节点，不再重复生成
	_build_platform()
	var index := 0
	for entry in SETS:
		_build_booth(entry, float(index) * PITCH)
		index += 1
	_build_containers(float(SETS.size()) * PITCH + 0.6)


# 深色展台：隔开灰模的白地面，也让展位有统一的"底座"
func _build_platform() -> void:
	var width := PITCH * float(SETS.size()) + 6.4
	var plat := MeshInstance3D.new()
	plat.name = "ShowcasePlatform"
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.4, BOOTH_D + 2.4)
	plat.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.10)
	mat.roughness = 0.9
	plat.material_override = mat
	plat.position = Vector3(width * 0.5 - 2.2, BASE_Y - 0.2, 0.0)
	plat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plat)


func _build_booth(entry: Dictionary, offset_x: float) -> void:
	var booth := Node3D.new()
	booth.name = "Booth_" + str(entry["id"])
	booth.position = Vector3(offset_x, BASE_Y, 0.0)
	add_child(booth)

	var wall_mat := _material(str(entry["id"]) + "_wall")
	var floor_mat := _material(str(entry["id"]) + "_floor")
	var ceil_mat := _material(str(entry["id"]) + "_ceil")

	# 地 / 顶 / 背墙 / 左墙（正面朝观察者，右面敞开）
	_add_box(booth, "Floor", Vector3(BOOTH_W, 0.10, BOOTH_D), Vector3(0, 0.05, 0), floor_mat)
	_add_box(booth, "Ceiling", Vector3(BOOTH_W, 0.10, BOOTH_D), Vector3(0, BOOTH_H + 0.15, 0), ceil_mat)
	_add_box(booth, "WallBack", Vector3(BOOTH_W, BOOTH_H, 0.10), Vector3(0, BOOTH_H * 0.5 + 0.10, -BOOTH_D * 0.5), wall_mat)
	_add_box(booth, "WallLeft", Vector3(0.10, BOOTH_H, BOOTH_D), Vector3(-BOOTH_W * 0.5, BOOTH_H * 0.5 + 0.10, 0), wall_mat)

	# 一个 0.5m 立方体做尺度参考（同墙材质）
	_add_box(booth, "ScaleCube", Vector3(0.5, 0.5, 0.5), Vector3(-BOOTH_W * 0.5 + 0.45, 0.35, -BOOTH_D * 0.5 + 0.45), wall_mat)

	# 灯：开口前上方，别烤白天花板
	var light := OmniLight3D.new()
	light.name = "BoothLight"
	light.position = Vector3(0.15, BOOTH_H - 0.45, 1.35)
	light.omni_range = 6.0
	light.omni_attenuation = 0.9
	light.light_energy = float(entry["energy"])
	light.light_color = entry["light"]
	light.shadow_enabled = false
	booth.add_child(light)

	# 标题 + 说明
	var label := Label3D.new()
	label.name = "Title"
	label.text = "%s\n%s" % [entry["title"], entry["desc"]]
	label.font_size = 34
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, BOOTH_H + 0.6, 0.9)
	label.pixel_size = 0.0038
	label.modulate = Color(0.96, 0.94, 0.88)
	booth.add_child(label)


# 集装箱：三种尺寸的货柜，检查橙锈波纹铁平铺和接缝
func _build_containers(offset_x: float) -> void:
	var group := Node3D.new()
	group.name = "ContainerDisplay"
	group.position = Vector3(offset_x, BASE_Y, -0.4)
	add_child(group)

	var mat := _material("container_rust")
	_add_box(group, "ContainerBig", Vector3(2.2, 1.5, 1.5), Vector3(0, 0.75, 0), mat)
	_add_box(group, "ContainerMid", Vector3(1.6, 1.2, 1.2), Vector3(2.0, 0.6, 0.5), mat)
	_add_box(group, "ContainerSmall", Vector3(0.9, 0.9, 0.9), Vector3(3.5, 0.45, 0.9), mat)
	# 顶上一个竖直货柜，检查竖纹方向
	_add_box(group, "ContainerUpright", Vector3(1.2, 2.0, 1.0), Vector3(-1.8, 1.0, 0.6), mat)

	var light := OmniLight3D.new()
	light.name = "ContainerLight"
	light.position = Vector3(1.0, 2.6, 2.2)
	light.omni_range = 7.0
	light.omni_attenuation = 0.9
	light.light_energy = 2.6
	light.light_color = Color(1.0, 0.80, 0.62)
	light.shadow_enabled = false
	group.add_child(light)

	var label := Label3D.new()
	label.name = "Title"
	label.text = "%s\n%s" % [CONTAINER_TITLE, CONTAINER_DESC]
	label.font_size = 34
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(1.0, 2.55, 1.9)
	label.pixel_size = 0.0038
	label.modulate = Color(0.96, 0.94, 0.88)
	group.add_child(label)


func _material(surface_id: String) -> Material:
	var path := "res://data/materials/showcase/%s.tres" % surface_id
	var mat := load(path) as Material
	if mat == null:
		push_warning("[材质展示] 找不到 " + path)
	return mat


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	if mat != null:
		mesh.material_override = mat
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
