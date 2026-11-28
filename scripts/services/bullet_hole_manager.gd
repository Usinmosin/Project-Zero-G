extends Node

# 全局弹孔管理器：一个 MultiMesh 绘制所有弹孔，避免每个弹孔一个 draw call。
# 数量/存留时间由 Settings 控制，玩家可在设置菜单里改。
# 只负责“贴花视觉”，不参与伤害判定。

const HOLE_TEXTURE := preload("res://textures/fx/bullet_hole.png")

var _node: MultiMeshInstance3D = null
var _multimesh: MultiMesh = null
var _capacity: int = 0
var _next_slot: int = 0
var _expiry: PackedFloat64Array = PackedFloat64Array()
var _cleanup_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.bullet_hole_settings_changed.connect(_on_settings_changed)


func spawn(world_position: Vector3, normal: Vector3) -> void:
	if not _ensure_capacity():
		return
	var n := normal.normalized()
	if n.length() < 0.01:
		return
	var life := Settings.bullet_hole_lifetime
	if life <= 0.0:
		return

	var basis := _surface_basis(n)
	basis = basis.rotated(n, randf_range(0.0, TAU))
	var size := randf_range(0.18, 0.26)
	basis = basis.scaled(Vector3.ONE * size)
	var transform := Transform3D(basis, world_position + n * 0.012)

	var now := _now()
	var slot := -1
	for offset in _capacity:
		var index := (_next_slot + offset) % _capacity
		if _expiry[index] <= now:
			slot = index
			break
	if slot < 0:
		slot = _next_slot
	_next_slot = (slot + 1) % _capacity
	_expiry[slot] = now + life
	_multimesh.set_instance_transform(slot, transform)


func _process(delta: float) -> void:
	if not is_instance_valid(_node):
		return
	_cleanup_timer += delta
	if _cleanup_timer < 0.1:
		return
	_cleanup_timer = 0.0
	var now := _now()
	for index in _capacity:
		if _expiry[index] > 0.0 and _expiry[index] <= now:
			_expiry[index] = 0.0
			_multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


func _ensure_capacity() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var wanted := clampi(Settings.max_bullet_holes, 1, 2048)
	if is_instance_valid(_node) and _node.get_parent() == scene and _capacity == wanted:
		return true

	_rebuild(scene, wanted)
	return true


func _rebuild(scene: Node, capacity: int) -> void:
	if is_instance_valid(_node):
		_node.queue_free()
	_node = null
	_multimesh = null
	_capacity = capacity
	_next_slot = 0
	_expiry.resize(_capacity)
	_expiry.fill(0.0)

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := StandardMaterial3D.new()
	material.albedo_texture = HOLE_TEXTURE
	material.albedo_color = Color(0.92, 0.92, 0.92, 1)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.instance_count = _capacity
	_multimesh.mesh = quad
	for index in _capacity:
		_multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))

	_node = MultiMeshInstance3D.new()
	_node.name = "BulletHoles"
	_node.multimesh = _multimesh
	_node.material_override = material
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(_node)


func _on_settings_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _capacity != clampi(Settings.max_bullet_holes, 1, 2048):
		_rebuild(scene, clampi(Settings.max_bullet_holes, 1, 2048))


func _surface_basis(normal: Vector3) -> Basis:
	var up := Vector3.UP
	if absf(normal.dot(up)) > 0.95:
		up = Vector3.FORWARD
	var right := up.cross(normal).normalized()
	var true_up := normal.cross(right).normalized()
	return Basis(right, true_up, normal)


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func get_active_count() -> int:
	var now := _now()
	var count := 0
	for index in _capacity:
		if _expiry[index] > now:
			count += 1
	return count


func clear_all() -> void:
	if _multimesh == null:
		return
	for index in _capacity:
		_expiry[index] = 0.0
		_multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
