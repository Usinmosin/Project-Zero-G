class_name WorkstationPanel
extends CanvasLayer

# 基地工作台：改装 / 制造两个分支，共用工具槽。
# 工具安装后不消耗；材料消耗。
# 改装需要改枪工具，制造需要制造工具；没有工具时对应分支不可用。

const TAB_MOD := 0
const TAB_CRAFT := 1

var _base: Node
var _tab: int = TAB_MOD
var _weapon_index: int = 0
var _weapons: Array[ItemStack] = []
var _content: VBoxContainer = null
var _status: Label = null
var _tab_buttons: Array[Button] = []
var _crafting_picker: OptionButton = null
var _gunsmith_picker: OptionButton = null
var _weapon_picker: OptionButton = null
var _tier_label: Label = null
var _crafting_busy: bool = false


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
	_weapons = _collect_weapons()
	_weapon_index = 0
	_tab = TAB_MOD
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
	panel.custom_minimum_size = Vector2(940, 640)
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
	vbox.add_theme_constant_override("separation", 9)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "工作台"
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

	var tier_row := HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tier_row)
	_tier_label = _label("工作台等级：1", 12, Color(0.75, 0.85, 0.95))
	_tier_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_row.add_child(_tier_label)
	var upgrade := Button.new()
	upgrade.text = "升级工作台"
	upgrade.pressed.connect(_upgrade_workbench)
	tier_row.add_child(upgrade)

	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tool_row)
	tool_row.add_child(_label("制造工具", 12, Color(0.7, 0.8, 0.9)))
	_crafting_picker = OptionButton.new()
	_crafting_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crafting_picker.item_selected.connect(_on_tool_selected.bind("crafting"))
	tool_row.add_child(_crafting_picker)
	tool_row.add_child(_label("改枪工具", 12, Color(0.7, 0.8, 0.9)))
	_gunsmith_picker = OptionButton.new()
	_gunsmith_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gunsmith_picker.item_selected.connect(_on_tool_selected.bind("gunsmithing"))
	tool_row.add_child(_gunsmith_picker)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tab_row)
	for i in range(2):
		var b := Button.new()
		b.text = "改装" if i == TAB_MOD else "制造"
		b.custom_minimum_size = Vector2(120, 34)
		b.pressed.connect(_show_tab.bind(i))
		tab_row.add_child(b)
		_tab_buttons.append(b)

	var weapon_row := HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 8)
	vbox.add_child(weapon_row)
	weapon_row.add_child(_label("武器", 12, Color(0.7, 0.8, 0.9)))
	_weapon_picker = OptionButton.new()
	_weapon_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_picker.item_selected.connect(_on_weapon_selected)
	weapon_row.add_child(_weapon_picker)

	vbox.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.modulate = Color(0.8, 0.9, 0.85)
	vbox.add_child(_status)
	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close)
	vbox.add_child(close_button)


func _show_tab(tab: int) -> void:
	_tab = tab
	_refresh()


func _refresh() -> void:
	for child in _content.get_children():
		child.queue_free()
	if _status != null:
		_status.text = ""
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].modulate = Color(1, 0.82, 0.35) if i == _tab else Color.WHITE
	if _tier_label != null:
		_tier_label.text = "工作台等级：%d / 3" % _workbench_tier()
	_refresh_tool_pickers()
	_refresh_weapon_picker()
	_weapon_picker.visible = _tab == TAB_MOD
	if _tab == TAB_MOD:
		_build_mod_tab()
	else:
		_build_craft_tab()


func _build_mod_tab() -> void:
	var tool := _tool_id("gunsmithing")
	if tool == "":
		_content.add_child(_label("未安装改枪工具，无法改装。", 14, Color(1, 0.5, 0.4)))
		return
	if _weapons.is_empty():
		_content.add_child(_label("没有可改装的武器。", 14, Color(1, 1, 1, 0.5)))
		return
	_weapon_index = clampi(_weapon_index, 0, _weapons.size() - 1)
	var stack := _weapons[_weapon_index]
	var wd := stack.item as WeaponData
	if wd == null or stack.weapon_state == null:
		return
	if not wd.is_modding_available():
		_content.add_child(_label("这把武器没有开放改装接口。", 14, Color(1, 1, 1, 0.5)))
		return
	for slot in wd.get_enabled_mod_slots():
		_build_mod_row(stack, wd, slot)


func _build_craft_tab() -> void:
	var tool := _tool_id("crafting")
	if tool == "":
		_content.add_child(_label("未安装制造工具，无法制造。", 14, Color(1, 0.5, 0.4)))
		return
	if _crafting_busy:
		_content.add_child(_label("制造进行中，请等待完成。", 13, Color(1, 0.8, 0.35)))
	var count := 0
	for full_id in ContentRegistry.all_ids():
		var item := ContentRegistry.get_item(full_id)
		if item == null or item.craft_recipe == null:
			continue
		_build_recipe_card(item)
		count += 1
	if count == 0:
		_content.add_child(_label("当前没有可用配方。", 14, Color(1, 1, 1, 0.5)))


func _build_mod_row(stack: ItemStack, wd: WeaponData, slot: WeaponModSlotData) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := Label.new()
	name_label.text = slot.display_name
	name_label.custom_minimum_size = Vector2(100, 0)
	row.add_child(name_label)

	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var current := AttachmentService.get_installed_in_slot(stack.weapon_state, slot.id)
	var ids: Array[String] = [""]
	picker.add_item("（空）")
	var selected := 0
	for att in _owned_for_slot(slot.id):
		var suffix := "（工作台）" if att.requires_workbench else ""
		picker.add_item(att.display_name + suffix)
		ids.append(att.id)
		if current != null and current.id == att.id:
			selected = ids.size() - 1
	if current != null and not ids.has(current.id):
		picker.add_item(current.display_name + "（已装）")
		ids.append(current.id)
		selected = ids.size() - 1
	picker.select(selected)
	picker.item_selected.connect(_on_mod_selected.bind(stack, slot.id, ids))
	row.add_child(picker)
	_content.add_child(row)


func _build_recipe_card(item: ItemData) -> void:
	var recipe := item.craft_recipe
	var skill_level := _skill_level(recipe.required_skill_id)
	var skill_name := ContentRegistry.skill_display_name(recipe.required_skill_id) if recipe.required_skill_id != "" else "无"
	var tier_ok := CraftingService.station_ok(GameState.profile, recipe)
	var quality_ok := CraftingService.has_qualities(GameState.profile, recipe.required_qualities)
	var known_ok := not recipe.requires_known_recipe or (GameState.profile != null and GameState.profile.known_recipes.has(item.id))
	var can_base := CraftingService.can_craft(GameState.profile, item, skill_level)
	var batch_max := maxi(recipe.batch_max, 1)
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
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_label(item.display_name, 16, Color(0.82, 0.92, 0.85)))
	info.add_child(_label("技能：%s %d/%d" % [skill_name, skill_level, recipe.required_skill_level], 12,
		Color(0.7, 0.85, 0.9) if skill_level >= recipe.required_skill_level else Color(1, 0.5, 0.4)))
	if recipe.requires_known_recipe:
		info.add_child(_label("配方：%s" % ("已学会" if known_ok else "未学会"), 12,
			Color(0.7, 0.85, 0.9) if known_ok else Color(1, 0.5, 0.4)))
	else:
		info.add_child(_label("配方：技能达到后自动学会", 12, Color(0.65, 0.8, 0.9)))
	var tier_text := "工作台：T%d / 需要 T%d" % [_workbench_tier(), recipe.station_tier]
	info.add_child(_label(tier_text, 12, Color(0.7, 0.85, 0.9) if tier_ok else Color(1, 0.5, 0.4)))
	if not recipe.required_qualities.is_empty():
		var quality_names := "、".join(recipe.required_qualities)
		info.add_child(_label("工具品质：%s%s" % [quality_names, "" if quality_ok else "（不足）"], 12,
			Color(0.7, 0.9, 0.75) if quality_ok else Color(1, 0.5, 0.4)))
	if recipe.craft_time > 0.0:
		info.add_child(_label("制造时间：%.1f 秒/件 · 批量上限 %d" % [recipe.craft_time, batch_max], 12, Color(0.65, 0.8, 0.9)))
	for ing in recipe.ingredients:
		if ing == null or ing.item_id == "":
			continue
		var data := ContentRegistry.get_item(ing.item_id)
		var nm := data.display_name if data != null else ing.item_id
		var have := _count_item(ing.item_id)
		info.add_child(_label("材料：%s %d/%d" % [nm, have, ing.count], 12,
			Color(0.7, 0.85, 0.9) if have >= ing.count else Color(1, 0.5, 0.4)))
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	row.add_child(actions)
	var batch_row := HBoxContainer.new()
	batch_row.add_theme_constant_override("separation", 4)
	actions.add_child(batch_row)
	batch_row.add_child(_label("数量", 11, Color(1, 1, 1, 0.6)))
	var batch := SpinBox.new()
	batch.min_value = 1
	batch.max_value = batch_max
	batch.step = 1
	batch.value = 1
	batch.custom_minimum_size = Vector2(70, 30)
	batch_row.add_child(batch)
	var craft := Button.new()
	craft.text = "制造"
	craft.custom_minimum_size = Vector2(100, 34)
	craft.disabled = not (can_base and tier_ok and quality_ok) or _crafting_busy
	craft.pressed.connect(func(): _craft(item, int(batch.value)))
	actions.add_child(craft)
	if not recipe.disassemble_yield.is_empty():
		var disassemble := Button.new()
		disassemble.text = "拆解"
		disassemble.custom_minimum_size = Vector2(100, 30)
		disassemble.disabled = _count_item(item.id) < 1
		disassemble.pressed.connect(func(): _disassemble(item))
		actions.add_child(disassemble)


func _craft(item: ItemData, batch: int = 1) -> void:
	if item == null or item.craft_recipe == null or _crafting_busy:
		return
	var recipe := item.craft_recipe
	batch = clampi(batch, 1, maxi(recipe.batch_max, 1))
	var skill_level := _skill_level(recipe.required_skill_id)
	if not CraftingService.can_craft(GameState.profile, item, skill_level) \
		or not CraftingService.station_ok(GameState.profile, recipe) \
		or not CraftingService.has_qualities(GameState.profile, recipe.required_qualities) \
		or not _has_batch_ingredients(recipe, batch):
		_status.text = "无法制造：检查技能、工作台等级、工具品质或材料。"
		return
	for ing in recipe.ingredients:
		if ing != null and ing.item_id != "":
			_consume_item(ing.item_id, ing.count * batch)
	_crafting_busy = true
	var total_time := maxf(recipe.craft_time, 0.0) * batch
	_status.text = "制造中：%s ×%d（%.1f 秒）" % [item.display_name, batch, total_time]
	if total_time > 0.0:
		await get_tree().create_timer(total_time).timeout
	for i in range(batch):
		var stack := ItemStack.new()
		stack.item = item
		stack.count = maxi(recipe.output_count, 1)
		GameState.profile.stash.append(stack)
	_crafting_busy = false
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()
	_status.text = "已制造 %s ×%d。" % [item.display_name, batch]


func _has_batch_ingredients(recipe: CraftRecipeData, batch: int) -> bool:
	for ing in recipe.ingredients:
		if ing != null and ing.item_id != "" and _count_item(ing.item_id) < ing.count * batch:
			return false
	return true


func _disassemble(item: ItemData) -> void:
	if item == null or item.craft_recipe == null or _crafting_busy:
		return
	var recipe := item.craft_recipe
	if _count_item(item.id) < 1:
		_status.text = "没有可拆解的 " + item.display_name
		return
	_consume_item(item.id, 1)
	for ing in recipe.disassemble_yield:
		if ing == null or ing.item_id == "":
			continue
		var data := ContentRegistry.get_item(ing.item_id)
		if data == null:
			continue
		var stack := ItemStack.new()
		stack.item = data
		stack.count = ing.count
		GameState.profile.stash.append(stack)
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()
	_status.text = "已拆解 %s。" % item.display_name


func _workbench_tier() -> int:
	return GameState.profile.workbench_tier if GameState.profile != null else 1


func _upgrade_workbench() -> void:
	if GameState.profile == null:
		return
	if GameState.profile.workbench_tier >= 3:
		_status.text = "工作台已是最高等级。"
		return
	var cost := 750 * GameState.profile.workbench_tier
	if GameState.profile.currency < cost:
		_status.text = "升级工作台需要 ¥%d。" % cost
		return
	GameState.profile.currency -= cost
	GameState.profile.workbench_tier += 1
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()
	_status.text = "工作台升级到 T%d。" % GameState.profile.workbench_tier


# ==================== 工具 ====================

func _on_tool_selected(index: int, tool_type: String) -> void:
	var picker := _crafting_picker if tool_type == "crafting" else _gunsmith_picker
	var current := _tool_id(tool_type)
	var target_id := ""
	if index > 0:
		var ids: Array[String] = [""]
		for tool in _owned_tools(tool_type):
			ids.append(tool.id)
		if current != "" and not ids.has(current):
			ids.append(current)
		if index < ids.size():
			target_id = ids[index]
	if target_id == current:
		return
	if current != "":
		_return_tool(current)
	if target_id != "":
		_consume_item(target_id, 1)
		GameState.profile.workbench_tools[tool_type] = target_id
	else:
		GameState.profile.workbench_tools.erase(tool_type)
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()
	_status.text = "工具已更新。"


func _refresh_tool_pickers() -> void:
	for pair in [["crafting", _crafting_picker], ["gunsmithing", _gunsmith_picker]]:
		var tool_type: String = pair[0]
		var picker: OptionButton = pair[1]
		picker.clear()
		picker.add_item("（空）")
		var current := _tool_id(tool_type)
		var ids: Array[String] = [""]
		for tool in _owned_tools(tool_type):
			picker.add_item(tool.display_name)
			ids.append(tool.id)
		if current != "" and not ids.has(current):
			var data := ContentRegistry.get_item(current)
			picker.add_item((data.display_name if data != null else current) + "（已装）")
			ids.append(current)
		var selected := 0
		for i in range(ids.size()):
			if ids[i] == current:
				selected = i
		picker.select(selected)


func _tool_id(tool_type: String) -> String:
	if GameState.profile == null:
		return ""
	return str(GameState.profile.workbench_tools.get(tool_type, ""))


func _owned_tools(tool_type: String) -> Array[ToolData]:
	var out: Array[ToolData] = []
	if GameState.profile == null:
		return out
	for stack in _all_stacks():
		if stack != null and stack.item is ToolData:
			var tool := stack.item as ToolData
			if tool.type_id() == tool_type:
				out.append(tool)
	return out


func _return_tool(tool_id: String) -> void:
	var data := ContentRegistry.get_item(tool_id)
	if data == null:
		return
	var stack := ItemStack.new()
	stack.item = data
	stack.count = 1
	GameState.profile.stash.append(stack)


func _all_stacks() -> Array:
	var out: Array = []
	if GameState.profile == null:
		return out
	out.append_array(GameState.profile.stash)
	out.append_array(GameState.profile.backpack)
	return out


# ==================== 武器 ====================

func _on_weapon_selected(index: int) -> void:
	_weapon_index = index
	_refresh()


func _refresh_weapon_picker() -> void:
	if _weapon_picker == null:
		return
	_weapon_picker.clear()
	for stack in _weapons:
		var wd := stack.item as WeaponData
		_weapon_picker.add_item(stack.get_display_name() if stack.has_method("get_display_name") else (wd.display_name if wd != null else "武器"))
	if _weapon_index >= 0 and _weapon_index < _weapon_picker.item_count:
		_weapon_picker.select(_weapon_index)


func _on_mod_selected(index: int, stack: ItemStack, slot_id: String, ids: Array[String]) -> void:
	if stack == null or stack.weapon_state == null:
		return
	var wd := stack.item as WeaponData
	var target_id: String = ids[index] if index >= 0 and index < ids.size() else ""
	var current := AttachmentService.get_installed_in_slot(stack.weapon_state, slot_id)
	var target := AttachmentService.get_attachment(target_id) if target_id != "" else null
	if current != null:
		var removed := AttachmentService.uninstall_group(stack.weapon_state, slot_id)
		for att in removed:
			_add_to_stash(att)
	if target != null:
		if AttachmentService.install(wd, stack.weapon_state, target):
			_consume_item(target.id, 1)
			_status.text = "已安装 %s。" % target.display_name
		else:
			_status.text = "安装失败：接口不兼容或已占用。"
	else:
		_status.text = "已卸下配件。"
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_weapons = _collect_weapons()
	_refresh()


func _owned_for_slot(slot_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	for att in AttachmentService.attachments_for_slot(slot_id):
		if _count_item(att.id) > 0:
			out.append(att)
	return out


func _collect_weapons() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if GameState.profile == null:
		return out
	var stacks: Array = []
	stacks.append_array(GameState.profile.equipped_weapons)
	stacks.append_array(GameState.profile.stash)
	stacks.append_array(GameState.profile.backpack)
	for stack in stacks:
		if stack != null and stack.item is WeaponData and stack.weapon_state != null:
			out.append(stack)
	return out


# ==================== 公共 ====================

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
	for stack in _all_stacks():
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


func _add_to_stash(att: AttachmentData) -> void:
	var stack := ItemStack.new()
	stack.item = att
	stack.count = 1
	GameState.profile.stash.append(stack)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
