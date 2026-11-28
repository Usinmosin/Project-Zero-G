extends Node3D

# A+C 的“表面血”：A 的大块贴图血斑 + C 的程序化血点。
# 由 blood_spray.gd 在命中点附近的地面/墙面生成。

const SPLAT_TEXTURE := preload("res://textures/fx/blood_splat.png")
const SPOT_SHADER := preload("res://scripts/effects/blood_spot.gdshader")
const SPOT_MASK := preload("res://textures/fx/blood_spot_mask.png")

const HOLD_TIME := 22.0
const FADE_TIME := 4.0

var _surfaces: Array[MeshInstance3D] = []
var _fading := false


func _ready() -> void:
	add_to_group("blood_decals")


func setup(surface_position: Vector3, normal: Vector3, size: float, color: Color, spot_count: int) -> void:
	var n := normal.normalized()
	if n.length() < 0.01:
		n = Vector3.UP
	var basis := _surface_basis(n)
	global_transform = Transform3D(basis, surface_position + n * 0.04)

	# A 的大血斑：保留 1024 贴图的细节和飞溅边缘
	var splat := _make_quad(size, size, _make_splat_material(color))
	splat.rotation.z = randf_range(0.0, TAU)
	add_child(splat)
	_surfaces.append(splat)

	# C 的小血点：围绕主血斑随机分布，增加“粘附”感
	for i in spot_count:
		var spot_size := randf_range(0.12, 0.32) * clampf(size, 0.8, 1.6)
		var spot := _make_quad(spot_size, spot_size, _make_spot_material(color))
		var angle := TAU * float(i) / float(maxi(spot_count, 1)) + randf_range(-0.35, 0.35)
		var radius := size * randf_range(0.58, 0.92)
		spot.position = Vector3(cos(angle) * radius, sin(angle) * radius, 0.012 + float(i) * 0.0002)
		spot.rotation.z = randf_range(0.0, TAU)
		add_child(spot)
		_surfaces.append(spot)

	_start_fade()


func _surface_basis(normal: Vector3) -> Basis:
	var up := Vector3.UP
	if absf(normal.dot(up)) > 0.95:
		up = Vector3.FORWARD
	var right := up.cross(normal).normalized()
	var true_up := normal.cross(right).normalized()
	return Basis(right, true_up, normal)


func _make_quad(width: float, height: float, material: Material) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var instance := MeshInstance3D.new()
	instance.mesh = quad
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _make_splat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = SPLAT_TEXTURE
	material.albedo_color = Color(color.r * 1.15, color.g * 1.15, color.b * 1.15, 1.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


func _make_spot_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SPOT_SHADER
	material.set_shader_parameter("ColorParameter", color)
	material.set_shader_parameter("spot_mask", SPOT_MASK)
	return material


func _start_fade() -> void:
	await get_tree().create_timer(HOLD_TIME).timeout
	if not is_instance_valid(self) or _fading:
		return
	_fading = true
	var tween := create_tween().set_parallel(true)
	for surface in _surfaces:
		if is_instance_valid(surface):
			tween.tween_property(surface, "transparency", 1.0, FADE_TIME)
	await tween.finished
	if is_instance_valid(self):
		queue_free()
