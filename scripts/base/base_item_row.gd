class_name BaseItemRow
extends Button

# 仓库 / 背包里的一行物品。
# 单击 = 转移（Shift+单击只转移 1 个），也可以直接拖拽到武器槽或另一个容器。

signal row_pressed(source: String, index: int)
signal context_requested(source: String, index: int)
signal reload_requested(weapon_source: String, weapon_index: int, data: Dictionary)

var source: String = ""
var index: int = 0
var stack: ItemStack = null
var drop_zone: ItemDropZone = null   # 拖到这一行上时，转发给所属容器
var show_category: bool = true       # 行首显示 [武器] / [弹药] 之类


func setup(p_source: String, p_index: int, p_stack: ItemStack) -> void:
	source = p_source
	index = p_index
	stack = p_stack
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	tooltip_text = _build_tooltip()
	text = _line_text()
	add_theme_color_override("font_color", _line_color())
	# 行高稍微大一点，方便点中也方便拖
	custom_minimum_size = Vector2(0, 30)
	icon = stack.item.icon if stack != null and stack.item != null else null
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_theme_constant_override("icon_max_width", 18)


func _line_text() -> String:
	if stack == null or stack.item == null:
		return ""
	var line := stack.get_display_name()
	if show_category:
		line = ItemCatalog.tag(stack.item) + line
	if stack.count > 1:
		line += "  ×%d" % stack.count
	if stack.item is WeaponData:
		var wd := stack.item as WeaponData
		var mag := 0
		if stack.weapon_state != null:
			mag = stack.weapon_state.magazine_ammo
		line += "   [%d/%d]" % [mag, wd.max_ammo]
	return line


func _build_tooltip() -> String:
	if stack == null or stack.item == null:
		return ""
	var item := stack.item
	var lines: PackedStringArray = PackedStringArray([stack.get_display_name()])
	if item.description != "":
		lines.append(item.description)
	lines.append("体积 %.2f · 重量 %.2f · 价值 ¥%d" % [item.volume, item.weight, item.base_value])
	if item is WeaponData:
		var wd := item as WeaponData
		lines.append("口径 %s · 弹匣容量 %d" % [wd.caliber, wd.max_ammo])
		if stack.weapon_state != null:
			var dur_text := "枪管 %.0f" % AttachmentService.barrel_durability(wd, stack.weapon_state)
			if wd.action_durability_enabled():
				dur_text += " · 枪机 %.0f" % AttachmentService.action_durability(wd, stack.weapon_state)
			lines.append("当前弹匣 %d · %s" % [stack.weapon_state.magazine_ammo, dur_text])
	if item is WeaponData:
		lines.append("右键：装备/装填/退出弹匣/查看/丢弃")
		lines.append("把同口径弹药拖到这把武器上可以装填")
	else:
		lines.append("右键：查看/丢弃")
	lines.append("单击转移，Shift+单击只转移 1 个；也可以拖拽")
	return "\n".join(lines)


func _line_color() -> Color:
	if stack == null or stack.item == null:
		return Color(0.92, 0.92, 0.92)
	return ItemCatalog.category_color(ItemCatalog.category_of(stack.item))


func _pressed() -> void:
	row_pressed.emit(source, index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			context_requested.emit(source, index)
			accept_event()


# ==================== 拖拽 ====================
func _get_drag_data(_at_position: Vector2) -> Variant:
	if stack == null or stack.item == null:
		return null

	var preview := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.15, 0.95)
	style.border_color = Color(0.35, 0.55, 0.85, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	preview.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = _line_text()
	label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	preview.add_child(label)
	set_drag_preview(preview)

	return {"source": source, "index": index, "stack": stack}


# 行本身也接受投放：武器接受同口径弹药装填；其余交给所属容器处理
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if _is_ammo_reload(data):
		return true
	return drop_zone != null and drop_zone.can_accept(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _is_ammo_reload(data):
		reload_requested.emit(source, index, data)
		return
	if drop_zone != null:
		drop_zone.handle_drop(data)


func _is_ammo_reload(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if stack == null or not (stack.item is WeaponData):
		return false
	var ammo_stack = data.get("stack")
	if not (ammo_stack is ItemStack) or ammo_stack.item == null:
		return false
	if ammo_stack.item.item_type != ItemData.ItemType.AMMO:
		return false
	if str(data.get("source", "")) not in ["stash", "backpack"]:
		return false
	return ammo_stack.item.caliber == (stack.item as WeaponData).caliber
