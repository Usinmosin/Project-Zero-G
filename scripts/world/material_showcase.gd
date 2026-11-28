class_name MaterialShowcase
extends Node3D

# 材质展示区：6 个并排展位，每个展位是天/地/两面墙 + 一盏灯 + 标签。
# 只用来「看材质」，所以不生成碰撞、不进敌人容器，放在灰模地图的空地上。
# 用脚本生成而不是手摆节点：改颜色/材质只改下面的 SETS。

const BOOTH_W := 2.8
const BOOTH_D := 2.8
const BOOTH_H := 2.75
const PITCH := 3.3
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
		"id": "q3_rust",
		"title": "B · Q3 铁锈厂房",
		"desc": "橙锈波纹铁 / 铁格栅地 / 锈蚀顶板",
		"light": Color(1.0, 0.76, 0.55),
		"energy": 2.6,
	},
	{
		"id": "q3_blue",
		"title": "C · Q3 蓝钢科技",
		"desc": "冷蓝钢板 / 铆钉地板 / 通风格顶",
		"light": Color(0.82, 0.90, 1.0),
		"energy": 2.8,
	},
	{
		"id": "doom_toxic",
		"title": "D · Doom 毒废料",
		"desc": "毒绿涂装 / 污渍水泥地 / 脏顶板",
		"light": Color(0.88, 1.0, 0.78),
		"energy": 2.4,
	},
	{
		"id": "quake_stone",
		"title": "E · Quake 哥特石厅",
		"desc": "旧砖墙 / 冷灰石地 / 粗石顶",
		"light": Color(1.0, 0.88, 0.76),
		"energy": 2.6,
	},
	{
		"id": "doom_marble",
		"title": "F · Doom 绿大理石",
		"desc": "暗绿大理 / 墨绿纹地 / 灰绿石顶",
		"light": Color(0.88, 1.0, 0.88),
		"energy": 2.4,
	},
]


func _ready() -> void:
	_build_platform()
	var index := 0
	for entry in SETS:
		_build_booth(entry, float(index) * PITCH)
		index += 1


# 深色展台：隔开灰模的白地面，也让展位有统一的"底座"
func _build_platform() -> void:
	var plat := MeshInstance3D.new()
	plat.name = "ShowcasePlatform"
	var box := BoxMesh.new()
	box.size = Vector3(PITCH * float(SETS.size()) + 0.8, 0.4, BOOTH_D + 2.4)
	plat.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.10)
	mat.roughness = 0.9
	plat.material_override = mat
	plat.position = Vector3(PITCH * float(SETS.size() - 1) * 0.5, BASE_Y - 0.2, 0.0)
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

	# 地 / 顶
	_add_box(booth, "Floor", Vector3(BOOTH_W, 0.10, BOOTH_D), Vector3(0, 0.05, 0), floor_mat)
	_add_box(booth, "Ceiling", Vector3(BOOTH_W, 0.10, BOOTH_D), Vector3(0, BOOTH_H + 0.15, 0), ceil_mat)
	# 背墙 / 左墙（正面朝观察者，右面敞开）
	_add_box(booth, "WallBack", Vector3(BOOTH_W, BOOTH_H, 0.10), Vector3(0, BOOTH_H * 0.5 + 0.10, -BOOTH_D * 0.5), wall_mat)
	_add_box(booth, "WallLeft", Vector3(0.10, BOOTH_H, BOOTH_D), Vector3(-BOOTH_W * 0.5, BOOTH_H * 0.5 + 0.10, 0), wall_mat)

	# 一个 0.5m 立方体做尺度参考（同墙材质）
	_add_box(booth, "ScaleCube", Vector3(0.5, 0.5, 0.5), Vector3(-BOOTH_W * 0.5 + 0.45, 0.35, -BOOTH_D * 0.5 + 0.45), wall_mat)

	# 灯：贴着顶，别让展位外溢太多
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
	label.no_depth_test = false
	label.position = Vector3(0, BOOTH_H + 0.6, 0.9)
	label.pixel_size = 0.0038
	label.modulate = Color(0.96, 0.94, 0.88)
	booth.add_child(label)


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
