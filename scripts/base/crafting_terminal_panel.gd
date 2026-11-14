class_name CraftingTerminalPanel
extends CanvasLayer

# 基地制造台：读取 ItemData.craft_recipe，检查技能/配方/材料并制造。
# 配方规则由 CraftingService 统一处理。

var _base: Node
var _content: VBoxContainer = null
var _status: Label = null


func _init(base: Node) -> void:
	_base = base
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80


func _ready() -> void:
	_build_ui()
	hide()


func open() -> void:
	if _base != null and _base.has_method("_sync_backpack_to_profile"):
		_base._sync_backpack_to_profile()
	show()
	_refresh()


func close() -> void:
	hide()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 620)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.075, 0.98)
	style.border_color = Color(0.3, 0.35, 0.5, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "制造台"
	title.add_theme_font_size_override("font_size", 24)
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint := Label.new()
	hint.text = "Esc 关闭"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.55)
	header.add_child(hint)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.modulate = Color(0.8, 0.9, 0.85)
	vbox.add_child(_status)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close)
	vbox.add_child(close_button)


func _refresh() -> void:
	for child in _content.get_children():
		child.queue_free()
	if _status != null:
		_status.text = ""
	var count := 0
	for full_id in ContentRegistry.all_ids():
		var item := ContentRegistry.get_item(full_id)
		if item == null or item.craft_recipe == null:
			continue
		_build_recipe_card(item)
		count += 1
	if count == 0:
		_content.add_child(_label("当前没有可用配方。", 14, Color(1, 1, 1, 0.5)))


func _build_recipe_card(item: ItemData) -> void:
	var recipe := item.craft_recipe
	var skill_level := _skill_level(recipe.required_skill_id)
	var unlocked := CraftingService.recipe_unlocked(GameState.profile, item, skill_level)
	var missing := CraftingService.missing_ingredients(GameState.profile, recipe)

	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.085, 0.11, 1.0)
	style.border_color = Color(0.25, 0.3, 0.42, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", style)
	_content.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)

	info.add_child(_label(item.display_name, 17, Color(0.82, 0.92, 0.85)))
	if recipe.note != "":
		info.add_child(_label(recipe.note, 12, Color(1, 1, 1, 0.55)))
	var skill_name := ContentRegistry.skill_display_name(recipe.required_skill_id) if recipe.required_skill_id != "" else "无"
	info.add_child(_label("技能：%s %d/%d" % [skill_name, skill_level, recipe.required_skill_level], 12,
		Color(0.7, 0.85, 0.9) if skill_level >= recipe.required_skill_level else Color(1, 0.5, 0.4)))
	if recipe.requires_known_recipe:
		var known := GameState.profile != null and GameState.profile.known_recipes.has(item.id)
		info.add_child(_label("配方：%s" % ("已学会" if known else "未学会"), 12,
			Color(0.7, 0.85, 0.9) if known else Color(1, 0.5, 0.4)))
	else:
		info.add_child(_label("配方：技能达到后自动学会", 12, Color(0.65, 0.8, 0.9)))

	for ing in recipe.ingredients:
		if ing == null or ing.item_id == "":
			continue
		var data := ContentRegistry.get_item(ing.item_id)
		var name := data.display_name if data != null else ing.item_id
		var have := _count_item(ing.item_id)
		info.add_child(_label("材料：%s %d/%d" % [name, have, ing.count], 12,
			Color(0.7, 0.85, 0.9) if have >= ing.count else Color(1, 0.5, 0.4)))

	var craft := Button.new()
	craft.text = "制造"
	craft.custom_minimum_size = Vector2(100, 34)
	craft.disabled = not CraftingService.can_craft(GameState.profile, item, skill_level)
	if craft.disabled:
		if not unlocked:
			craft.tooltip_text = "技能不足、配方未学会或材料不足"
		else:
			craft.tooltip_text = "材料不足"
	craft.pressed.connect(_craft.bind(item))
	row.add_child(craft)


func _craft(item: ItemData) -> void:
	if item == null or item.craft_recipe == null:
		return
	var recipe := item.craft_recipe
	var skill_level := _skill_level(recipe.required_skill_id)
	if not CraftingService.can_craft(GameState.profile, item, skill_level):
		_status.text = "无法制造：检查技能、配方或材料。"
		return
	for ing in recipe.ingredients:
		if ing != null and ing.item_id != "":
			_consume_item(ing.item_id, ing.count)
	var stack := ItemStack.new()
	stack.item = item
	stack.count = 1
	GameState.profile.stash.append(stack)
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()
	_status.text = "已制造 %s。" % item.display_name


func _skill_level(skill_id: String) -> int:
	if skill_id == "":
		return 1
	if GameState.profile != null:
		var entry = GameState.profile.skills.get(skill_id, {})
		if typeof(entry) == TYPE_DICTIONARY:
			return int(entry.get("level", 1))
	return 1


func _count_item(item_id: String) -> int:
	var total := 0
	if GameState.profile == null:
		return 0
	for stack in GameState.profile.stash:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	for stack in GameState.profile.backpack:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	return total


func _consume_item(item_id: String, count: int) -> void:
	var remaining := count
	for list in [GameState.profile.stash, GameState.profile.backpack]:
		var i := 0
		while i < list.size() and remaining > 0:
			var stack: ItemStack = list[i]
			if stack == null or stack.item == null or stack.item.id != item_id:
				i += 1
				continue
			var take := mini(stack.count, remaining)
			stack.count -= take
			remaining -= take
			if stack.count <= 0:
				list.remove_at(i)
				continue
			i += 1


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
