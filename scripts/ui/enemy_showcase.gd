extends Node3D

# main 场景里的敌人图鉴：从 ContentRegistry 读取所有 EnemyData，自动摆一排展示台。
# 展示用敌人只保留外观/标签：关闭物理与 AI，移出 enemy 组，命中盒全部关闭。

@export var columns: int = 7
@export var spacing: Vector2 = Vector2(2.9, 3.8)
@export var enemy_scene: PackedScene = preload("res://scenes/entities/enemy.tscn")
@export var pedestal_radius: float = 0.9
@export var pedestal_height: float = 0.25

const BODY_PLAN_NAMES := ["人形", "四足", "无人机", "炮塔"]

var _showcase_enemies: Array[Enemy] = []


func _ready() -> void:
	call_deferred("_build")


func _build() -> void:
	for child in get_children():
		child.queue_free()

	var all_enemies := ContentRegistry.all_enemies()
	if all_enemies.is_empty():
		return

	var cols := clampi(columns, 1, maxi(all_enemies.size(), 1))
	var rows := int(ceil(float(all_enemies.size()) / float(cols)))
	for i in range(all_enemies.size()):
		var data: EnemyData = all_enemies[i]
		var col := i % cols
		var row := i / cols
		var pos := Vector3(
			(col - (cols - 1) * 0.5) * spacing.x,
			0.0,
			(row - (rows - 1) * 0.5) * spacing.y
		)
		_build_pedestal(pos)
		_build_enemy(data, pos, i)

	_build_title(Vector3(0.0, 4.6, 0.0))


func _build_pedestal(pos: Vector3) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = pedestal_radius
	mesh.bottom_radius = pedestal_radius * 1.05
	mesh.height = pedestal_height
	mesh_instance.mesh = mesh
	mesh_instance.position = pos + Vector3(0.0, pedestal_height * 0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.18, 0.22)
	material.roughness = 0.8
	mesh_instance.material_override = material
	add_child(mesh_instance)


func _build_enemy(data: EnemyData, pos: Vector3, index: int) -> void:
	var enemy := enemy_scene.instantiate() as Enemy
	enemy.enemy_data = data
	add_child(enemy)
	enemy.global_position = global_position + pos + Vector3(0.0, pedestal_height, 0.0)
	enemy.rotation.y = PI
	enemy.add_to_group("showcase_enemy")
	_showcase_enemies.append(enemy)

	# 展示用：关掉 AI / 物理，脱离 enemy 组，命中盒和本体都不参与战斗
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.remove_from_group("enemy")
	enemy.remove_from_group("enemy_patrol")
	var hitboxes := enemy.get_node_or_null("Hitboxes")
	if hitboxes != null:
		for hitbox in hitboxes.get_children():
			if hitbox is StaticBody3D:
				hitbox.collision_layer = 0
				hitbox.collision_mask = 0
	var collision := enemy.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null:
		collision.disabled = true
	if enemy._label != null:
		enemy._label.visible = false

	var info := Label3D.new()
	info.text = "%s\n%s · %s · %.0f HP" % [
		data.display_name,
		BODY_PLAN_NAMES[clampi(data.body_plan, 0, 3)],
		"生物" if data.is_biological else "机械",
		data.max_health,
	]
	info.position = pos + Vector3(0.0, 2.55 + (index % 2) * 0.5, 0.0)
	info.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	info.font_size = 38
	info.pixel_size = 0.005
	info.modulate = Color(1.0, 0.94, 0.82, 1.0)
	info.outline_size = 10
	info.no_depth_test = false
	add_child(info)


func _build_title(pos: Vector3) -> void:
	var title := Label3D.new()
	title.text = "敌人图鉴"
	title.position = pos
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.font_size = 44
	title.pixel_size = 0.005
	title.modulate = Color(0.75, 0.92, 1.0, 1.0)
	title.outline_size = 10
	add_child(title)
