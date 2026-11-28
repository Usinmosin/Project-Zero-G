class_name HeldThrowableView
extends Node3D

# 第一人称手持投掷物。监听 ThrowableHandController，不直接读输入/背包。
# 低模：木柄/球形/罐体，按 ThrowableData.visual_style 生成。

var _controller: ThrowableHandController = null
var _holder: Node3D = null
var _base_y := 0.0


func _ready() -> void:
	visible = false
	call_deferred("_connect_controller")


func _connect_controller() -> void:
	_controller = get_tree().get_first_node_in_group("throwable_hand_controller") as ThrowableHandController
	if _controller == null:
		return
	_controller.held_changed.connect(_on_held_changed)
	if _controller.is_holding():
		_on_held_changed(_controller.held_stack())


func _on_held_changed(stack: ItemStack) -> void:
	_clear()
	if stack == null or not (stack.item is ThrowableData):
		visible = false
		return
	visible = true
	_holder = Node3D.new()
	_holder.name = "HeldGrenade"
	_holder.position = Vector3(0.30, -0.24, -0.55)
	_holder.rotation_degrees = Vector3(-8, -22, 8)
	_holder.scale = Vector3.ONE * 0.9
	add_child(_holder)
	_base_y = _holder.position.y
	_build(stack.item as ThrowableData)


func _build(data: ThrowableData) -> void:
	match data.visual_style:
		ThrowableData.VisualStyle.STICK:
			_build_stick(data)
		ThrowableData.VisualStyle.CANISTER:
			_build_canister(data)
		_:
			_build_sphere(data)


func _build_stick(data: ThrowableData) -> void:
	var wood := _material(Color(0.34, 0.18, 0.09), 0.0, 0.05)
	var steel := _material(Color(0.20, 0.21, 0.23), 0.55, 0.35)
	_add_cylinder(Vector3(0, -0.02, 0), 0.032, 0.23, wood)
	_add_cylinder(Vector3(0, 0.14, 0), 0.062, 0.10, steel)
	_add_cylinder(Vector3(0, 0.205, 0), 0.012, 0.05, _material(Color(0.42, 0.38, 0.28), 0.2, 0.1))
	_add_cylinder(Vector3(0, -0.135, 0), 0.036, 0.025, steel)
	_add_hand()


func _build_sphere(data: ThrowableData) -> void:
	var body := _material(data.body_color, 0.15, 0.25)
	var band := _material(Color(0.55, 0.42, 0.12), 0.4, 0.3)
	_add_sphere(Vector3(0, 0, 0), 0.088, 0.17, body)
	_add_cylinder(Vector3(0, -0.015, 0), 0.091, 0.022, band)
	_add_cylinder(Vector3(0, 0.10, 0), 0.018, 0.055, _material(Color(0.30, 0.30, 0.32), 0.6, 0.25))
	_add_hand()


func _build_canister(data: ThrowableData) -> void:
	var body := _material(data.body_color, 0.35, 0.25)
	var band := _material(Color(0.10, 0.55, 0.75), 1.6, 0.15)
	_add_cylinder(Vector3(0, 0, 0), 0.052, 0.17, body)
	_add_cylinder(Vector3(0, 0.02, 0), 0.056, 0.025, band)
	_add_cylinder(Vector3(0, 0.10, 0), 0.025, 0.035, _material(Color(0.25, 0.25, 0.28), 0.5, 0.3))
	_add_hand()


func _add_hand() -> void:
	var glove := _material(Color(0.10, 0.08, 0.07), 0.0, 0.0)
	_add_box(Vector3(0, -0.16, 0), Vector3(0.095, 0.075, 0.09), glove)
	_add_box(Vector3(0.055, -0.12, 0.015), Vector3(0.035, 0.06, 0.035), glove)
	_add_cylinder(Vector3(0, -0.21, 0), 0.045, 0.12, glove)


func _add_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	_holder.add_child(node)


func _material(color: Color, emission_energy: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_cylinder(pos: Vector3, radius: float, height: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	_holder.add_child(node)


func _add_sphere(pos: Vector3, radius: float, height: float, mat: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 5
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	_holder.add_child(node)


func _clear() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null


func _process(_delta: float) -> void:
	if _holder == null:
		return
	_holder.position.y = _base_y + sin(Time.get_ticks_msec() * 0.003) * 0.004
