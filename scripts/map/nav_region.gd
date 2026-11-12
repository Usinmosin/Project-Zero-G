extends NavigationRegion3D

# 灰盒/模板地图的简易导航区域：在运行时生成一块矩形 NavigationMesh。
# 正式 GridMap 地图建议在编辑器里烘焙（NavigationRegion3D -> Bake NavigationMesh）。

@export var nav_size: Vector2 = Vector2(36.0, 36.0)
@export var nav_center: Vector2 = Vector2.ZERO
@export var nav_y: float = 0.05


func _ready() -> void:
	var mesh := NavigationMesh.new()
	var hx := nav_size.x * 0.5
	var hz := nav_size.y * 0.5
	var cx := nav_center.x
	var cz := nav_center.y

	mesh.set_vertices(PackedVector3Array([
		Vector3(cx - hx, nav_y, cz - hz),
		Vector3(cx + hx, nav_y, cz - hz),
		Vector3(cx + hx, nav_y, cz + hz),
		Vector3(cx - hx, nav_y, cz + hz),
	]))
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	navigation_mesh = mesh
