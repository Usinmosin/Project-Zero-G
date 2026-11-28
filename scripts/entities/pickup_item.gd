extends RigidBody3D
class_name PickupItem

# 存放在地上的物品堆
var item_stack: ItemStack


func _ready() -> void:
	add_to_group("interactable")


# 交互提示用
func get_interact_label() -> String:
	if item_stack == null or item_stack.item == null:
		return ""
	var count_text := "" if item_stack.count <= 1 else " ×%d" % item_stack.count
	return "拾取 %s%s" % [item_stack.item.display_name, count_text]


func get_interact_position() -> Vector3:
	return global_position + Vector3.UP * 0.3

# 在生成时调用，设置它是什么物品
func setup(stack: ItemStack) -> void:
	if stack == null or stack.item == null or stack.count <= 0:
		# 空堆不上地面，避免出现“×0”的拾取物
		queue_free()
		return
	item_stack = stack

	# 地面掉落优先使用物品自己的 2D 贴图（ItemData.icon）；
	# 没有贴图时保留灰盒方块 + 名字标签。
	var mesh := get_node_or_null("MeshInstance3D") as MeshInstance3D
	var icon: Texture2D = stack.item.icon if stack.item != null else null
	if icon != null:
		if mesh != null:
			mesh.visible = false
		var existing := get_node_or_null("IconSprite") as Sprite3D
		if existing == null:
			existing = Sprite3D.new()
			existing.name = "IconSprite"
			add_child(existing)
		existing.texture = icon
		existing.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		existing.position = Vector3(0, 0.35, 0)
		var max_dim := maxi(icon.get_width(), icon.get_height())
		existing.pixel_size = 0.8 / float(maxi(max_dim, 1))
	else:
		var old_sprite := get_node_or_null("IconSprite") as Sprite3D
		if old_sprite != null:
			old_sprite.visible = false
		if mesh != null:
			mesh.visible = true
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.55, 0.58, 0.62)
			mesh.material_override = mat

	var label := get_node_or_null("DropLabel") as Label3D
	if label == null:
		label = Label3D.new()
		label.name = "DropLabel"
		add_child(label)
		label.position = Vector3(0, 0.75, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 28
		label.outline_size = 8
		label.modulate = Color(1, 1, 1, 0.9)
	var count_text := "" if stack.count <= 1 else " ×%d" % stack.count
	label.text = stack.get_display_name() + count_text

	# 给一点随机旋转，让掉在地上的东西看起来更自然
	rotation.x = randf_range(-PI / 8.0, PI / 8.0)
	rotation.z = randf_range(-PI / 8.0, PI / 8.0)

	# 给它一个随机的初始力（丢出去的感觉）
	var throw_force := Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 2.0), randf_range(-1.5, 1.5))
	apply_central_impulse(throw_force)

# ==================== 可搜刮（容器）====================
# 穿戴容器丢到地上后，蹲下来能翻里面的东西
func is_searchable() -> bool:
	return item_stack != null and item_stack.is_container()


func open_loot() -> void:
	var ui = get_tree().get_first_node_in_group("loot_window")
	if ui != null and ui.has_method("open_loot"):
		ui.open_loot(self)


func get_display_name() -> String:
	return item_stack.get_display_name() if item_stack != null else "物品"


func get_loot_items() -> Array[ItemStack]:
	if item_stack == null:
		return []
	return item_stack.contents


func get_equipment_loot() -> Array:
	return []


func take_item(index: int, amount: int = 1) -> int:
	if item_stack == null or index < 0 or index >= item_stack.contents.size() or amount <= 0:
		return 0
	var taken := ItemContainerService.take_at(item_stack, index, amount)
	return taken.count if taken != null else 0


func add_loot_item(item: ItemData, count: int = 1) -> void:
	if item_stack == null or item == null or count <= 0:
		return
	ItemContainerService.store(item_stack, item, count)


# 把容器本体（连同里面的东西）交出去
func take_container() -> ItemStack:
	var stack := item_stack
	item_stack = null
	queue_free()
	return stack