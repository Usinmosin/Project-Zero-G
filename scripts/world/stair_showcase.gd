class_name StairShowcase
extends Node3D

# 楼梯展示区：两版「金属镂空踏步」，区别在背后的墙（木墙按参考图，混凝土作为备选）。
# 楼梯本体是 scenes/world/stairs.tscn（可复用模块），这里只负责摆位、墙材质和灯。

const STAIRS := preload("res://scenes/world/stairs.tscn")
const KIT := "res://data/materials/kit/"

const RUNS := [
	{
		"name": "MetalWood",
		"x": -3.0,
		"wall": "wood_plank",
		"sides": 2,
		"label": "A · 金属镂空踏步 + 木墙（参考图）",
		"light": Color(1.0, 0.88, 0.74),
	},
	{
		"name": "MetalConcrete",
		"x": 3.6,
		"wall": "concrete_wall",
		"sides": 3,
		"label": "B · 金属镂空踏步 + 混凝土墙",
		"light": Color(0.92, 0.94, 1.0),
	},
]


func _ready() -> void:
	if get_child_count() > 0:
		return  # 已烘焙成场景节点，不再重复生成
	_build_platform(9.2, 7.6)
	for entry in RUNS:
		_build_run(entry)


func _build_run(entry: Dictionary) -> void:
	var stairs := STAIRS.instantiate() as ModularStairs
	stairs.name = "Stairs_" + str(entry["name"])
	stairs.style = ModularStairs.Style.RUST_METAL
	stairs.open_riser = true
	stairs.wall_sides = int(entry["sides"])
	stairs.steps = 12
	stairs.rise = 0.18
	stairs.run = 0.30
	stairs.width = 1.4
	stairs.wall_material = load(KIT + str(entry["wall"]) + ".tres") as Material
	stairs.label_text = str(entry["label"])
	stairs.position = Vector3(float(entry["x"]), 0.02, 0.0)
	add_child(stairs)

	# 底部一盏灯照亮踏板/钢梁，顶部一盏补亮背景墙
	var bottom_light := OmniLight3D.new()
	bottom_light.name = "LightBottom_" + str(entry["name"])
	bottom_light.position = Vector3(float(entry["x"]) + 0.5, 2.5, 2.6)
	bottom_light.omni_range = 9.0
	bottom_light.omni_attenuation = 0.8
	bottom_light.light_energy = 3.6
	bottom_light.light_color = entry["light"]
	bottom_light.shadow_enabled = false
	add_child(bottom_light)

	var top_light := OmniLight3D.new()
	top_light.name = "LightTop_" + str(entry["name"])
	top_light.position = Vector3(float(entry["x"]), 4.3, 6.2)
	top_light.omni_range = 6.5
	top_light.omni_attenuation = 0.9
	top_light.light_energy = 2.2
	top_light.light_color = Color(0.94, 0.92, 0.88)
	top_light.shadow_enabled = false
	add_child(top_light)


# 展示区底座，避免楼梯直接落在灰模白地面上
func _build_platform(width: float, depth: float) -> void:
	var plat := MeshInstance3D.new()
	plat.name = "StairPlatform"
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.3, depth)
	plat.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09)
	mat.roughness = 0.95
	plat.material_override = mat
	plat.position = Vector3(0.3, -0.13, 2.7)
	plat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plat)
