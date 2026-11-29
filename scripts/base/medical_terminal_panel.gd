class_name MedicalTerminalPanel
extends CanvasLayer

# 基地医疗终端：安装/卸下身体变异与器官改造。
# 规则来自 BodyModifierData：
#   install_station / required_skill_id / required_skill_level / required_items
# 安装消耗 1 个器官/变异物品本身 + required_items。

var _base: Node
var _content: VBoxContainer = null
var _status: Label = null
var _title: Label = null
var _tool_slot: StationToolSlot = null
var _tool_tray: HFlowContainer = null
var _tool_rack: StationToolRack = null
var _tool_popup: PopupMenu = null
var _choose_type: String = ""
var _choose_ids: Array[String] = []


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
	style.border_color = Color(0.25, 0.45, 0.42, 1.0)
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
	_title = Label.new()
	_title.text = "医疗终端 · 身体改造"
	_title.add_theme_font_size_override("font_size", 24)
	header.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint := Label.new()
	hint.text = "Esc 关闭"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.55)
	header.add_child(hint)

	vbox.add_child(HSeparator.new())
	_build_tool_section(vbox)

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
	_status.text = ""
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
	var med_level := _skill_level("medical")
	_content.add_child(_label("医疗等级：%d" % med_level, 16, Color(0.55, 0.85, 0.8)))
	_content.add_child(_label("安装会消耗本体、麻醉剂与需求物品；卸下会退回仓库。", 13, Color(1, 1, 1, 0.55)))
	_build_power_section()
	_refresh_tool_section()
	if _current_tool() == "":
		_content.add_child(_label("未安装医疗工具，无法进行器官改造。", 13, Color(1, 0.5, 0.4)))

	for mod in ContentRegistry.all_body_mods():
		_build_mod_card(mod, med_level)


func _build_tool_section(parent: VBoxContainer) -> void:
	_tool_rack = StationToolRack.new()
	parent.add_child(_tool_rack)
	_tool_rack.setup("medical", self)


func _refresh_tool_section() -> void:
	if _tool_rack != null:
		_tool_rack.refresh()


func _owns_tool(tool_id: String) -> bool:
	for stack in _all_stacks():
		if stack != null and stack.item != null and stack.item.id == tool_id:
			return true
	return false


func _install_tool(tool_id: String, tool_type: String) -> void:
	if GameState.profile == null or tool_id == "":
		return
	var data := ContentRegistry.get_item(tool_id) as ToolData
	if data == null or data.type_id() != tool_type:
		_status.text = "工具类型和槽位不匹配，不能安装。"
		return
	if _current_tool() == tool_id:
		_status.text = "这件工具已经装在医疗终端上了。"
		return
	if not _owns_tool(tool_id):
		_status.text = "仓库/背包里没有这件工具。"
		return
	var old := _current_tool()
	if old != "":
		_return_tool(old)
	_consume_item(tool_id, 1)
	GameState.profile.medical_tool = tool_id
	_persist()
	_refresh()
	_status.text = "已安装 %s。" % data.display_name


func _uninstall_tool(_tool_type: String) -> void:
	if GameState.profile == null:
		return
	var tool_id := _current_tool()
	if tool_id == "":
		return
	_return_tool(tool_id)
	GameState.profile.medical_tool = ""
	_persist()
	_refresh()
	_status.text = "医疗工具已卸下并放回仓库。"


func _on_tool_dropped(_tool_type: String, data: Dictionary) -> void:
	_install_tool(str(data.get("tool_id", "")), "medical")


func _choose_tool(_tool_type: String) -> void:
	var owned: Array[ToolData] = []
	for stack in _all_stacks():
		if stack != null and stack.item is ToolData:
			var t := stack.item as ToolData
			if t.type_id() == "medical":
				owned.append(t)
	if owned.is_empty():
		_status.text = "仓库/背包里没有医疗工具。"
		return
	if _tool_popup == null:
		_tool_popup = PopupMenu.new()
		add_child(_tool_popup)
		_tool_popup.id_pressed.connect(_on_choose_id)
	_tool_popup.clear()
	_choose_ids.clear()
	for t in owned:
		_tool_popup.add_item("%s（%s）" % [t.display_name, t.qualities_text()])
		_choose_ids.append(t.id)
	_choose_type = "medical"
	_tool_popup.position = get_viewport().get_mouse_position()
	_tool_popup.popup()


func _on_choose_id(index: int) -> void:
	if index >= 0 and index < _choose_ids.size():
		_install_tool(_choose_ids[index], _choose_type)


func _return_tool(tool_id: String) -> void:
	var data := ContentRegistry.get_item(tool_id)
	if data == null:
		return
	var stack := ItemStack.new()
	stack.item = data
	stack.count = 1
	GameState.profile.stash.append(stack)


func _persist() -> void:
	if _base != null and _base.has_method("_persist"):
		_base._persist()


func _current_tool() -> String:
	if GameState.profile == null:
		return ""
	var arr := StationToolService.ids(GameState.profile, "medical")
	return arr[0] if not arr.is_empty() else ""


func _all_stacks() -> Array:
	var out: Array = []
	if GameState.profile == null:
		return out
	out.append_array(GameState.profile.stash)
	out.append_array(GameState.profile.backpack)
	return out


func _build_power_section() -> void:
	if GameState.profile == null:
		return
	var power := BionicService.power_kj(GameState.profile)
	var capacity := BionicService.capacity_kj(GameState.profile)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_label("仿生电力：%.0f / %.0f kJ" % [power, capacity], 15, Color(0.55, 0.85, 0.95)))
	var missing := capacity - power
	var charge := Button.new()
	charge.text = "充满（¥%d）" % BionicService.charge_cost(GameState.profile)
	charge.disabled = missing <= 0.01 or GameState.profile.currency < BionicService.charge_cost(GameState.profile)
	charge.pressed.connect(_charge_bionics)
	row.add_child(charge)
	_content.add_child(row)


func _charge_bionics() -> void:
	if GameState.profile == null:
		return
	var cost := BionicService.charge_cost(GameState.profile)
	if cost > GameState.profile.currency:
		_status.text = "资金不足，无法充电。"
		return
	GameState.profile.currency -= cost
	BionicService.set_power_kj(GameState.profile, BionicService.capacity_kj(GameState.profile))
	_after_change()
	_refresh()
	_status.text = "已充满仿生电力（花费 ¥%d）。" % cost

func _build_mod_card(mod: BodyModifierData, med_level: int) -> void:
	var installed := _is_installed(mod.id)
	var skill_ok := med_level >= mod.required_skill_level
	var tool_ok := _current_tool() != ""
	var feature_locked := mod.replace_limb and not GameFeatures.DISABILITY_ENABLED
	var organ_count := _count_item(mod.id)
	var install_count := BionicService.installed_count(GameState.profile, mod.id)
	var can_more := BionicService.can_install(GameState.profile, mod)
	var ingredient_ok := true
	if mod.is_bionic and mod.install_anesthetic and _count_item("anesthetic") < 1:
		ingredient_ok = false
	for ing in mod.required_items:
		if ing == null or ing.item_id == "":
			continue
		if _count_item(ing.item_id) < ing.count:
			ingredient_ok = false

	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.085, 0.11, 1.0)
	style.border_color = Color(0.22, 0.38, 0.35, 1.0) if installed else Color(0.16, 0.2, 0.26, 1.0)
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

	info.add_child(_label("%s  [%s]" % [mod.display_name, mod.category_name()], 17, Color(0.82, 0.92, 0.85)))
	if mod.description != "":
		info.add_child(_label(mod.description, 12, Color(1, 1, 1, 0.55)))
	info.add_child(_label(mod.effect_text(), 12, Color(0.78, 0.84, 0.9)))
	var station_text := "安装限制：医疗终端" if mod.requires_medical_terminal else "安装限制：可战地安装"
	info.add_child(_label(station_text, 12, Color(0.7, 0.8, 0.9)))
	var req := "需要医疗 %d 级" % mod.required_skill_level
	if not skill_ok:
		req += "（不足）"
	info.add_child(_label(req, 12, Color(0.65, 0.9, 0.7) if skill_ok else Color(1, 0.45, 0.4)))
	if mod.replace_limb:
		info.add_child(_label(
			"肢体替换：%s → %s" % [mod.part_id, "机械" if mod.limb_type == BodyModifierData.LimbType.MECHANICAL else "生物"],
			12, Color(0.55, 0.85, 1.0)
		))
	if mod.is_bionic:
		var limit_text := "∞" if mod.max_install < 0 else str(mod.max_install)
		info.add_child(_label("已安装：%d / %s" % [install_count, limit_text], 12,
			Color(0.55, 0.9, 0.65) if install_count > 0 else Color(0.7, 0.8, 0.9)))
		if mod.install_anesthetic:
			var have_anesthetic := _count_item("anesthetic")
			info.add_child(_label("麻醉剂：%d / 1" % have_anesthetic, 12,
				Color(0.7, 0.85, 0.9) if have_anesthetic >= 1 else Color(1, 0.5, 0.4)))
	if mod.install_risk > 0.0:
		info.add_child(_label("基础安装风险：%.0f%%（受难度影响）" % (mod.install_risk * 100.0), 12, Color(1, 0.7, 0.4)))

	var organ_have := _count_item(mod.id)
	var organ_line := "器官/变异本体：%d / 1" % organ_have
	info.add_child(_label(organ_line, 12, Color(0.7, 0.85, 0.9) if organ_have >= 1 else Color(1, 0.5, 0.4)))
	for ing in mod.required_items:
		if ing == null or ing.item_id == "":
			continue
		var item := ContentRegistry.get_item(ing.item_id)
		var name := item.display_name if item != null else ing.item_id
		var have := _count_item(ing.item_id)
		info.add_child(_label(
			"材料：%s %d / %d" % [name, have, ing.count],
			12, Color(0.7, 0.85, 0.9) if have >= ing.count else Color(1, 0.5, 0.4)
		))

	var actions := VBoxContainer.new()
	actions.custom_minimum_size = Vector2(120, 0)
	row.add_child(actions)
	var action := Button.new()
	if can_more:
		action.text = "安装"
		action.disabled = not (skill_ok and organ_count >= 1 and ingredient_ok and tool_ok) or feature_locked
		if feature_locked:
			action.tooltip_text = "残废/假肢系统尚未启用（占位）"
		elif not tool_ok:
			action.tooltip_text = "需要安装医疗工具"
		elif not skill_ok:
			action.tooltip_text = "医疗等级不足"
		elif organ_count < 1:
			action.tooltip_text = "没有这个器官/变异"
		elif not ingredient_ok:
			action.tooltip_text = "缺少安装材料"
		action.pressed.connect(_install.bind(mod))
	actions.add_child(action)
	if install_count > 0:
		var remove := Button.new()
		remove.text = "卸下"
		remove.pressed.connect(_uninstall.bind(mod))
		actions.add_child(remove)
		actions.add_child(_label("已安装 ×%d" % install_count, 12, Color(0.55, 0.9, 0.65)))


func _install(mod: BodyModifierData) -> void:
	if mod == null:
		return
	if not BionicService.can_install(GameState.profile, mod):
		_status.text = "%s 已达安装上限。" % mod.display_name
		return
	if mod.replace_limb and not GameFeatures.DISABILITY_ENABLED:
		_status.text = "残废/假肢系统尚未启用（占位）。"
		return
	if _current_tool() == "":
		_status.text = "需要先在医疗终端安装医疗工具。"
		return
	if mod.install_station != "" and mod.install_station != "medical_terminal":
		_status.text = "该改造需要其他终端：" + mod.install_station
		return
	if _count_item(mod.id) < 1:
		_status.text = "缺少器官/变异本体。"
		return
	for ing in mod.required_items:
		if ing != null and ing.item_id != "" and _count_item(ing.item_id) < ing.count:
			_status.text = "缺少材料：%s。" % ing.item_id
			return

	if mod.is_bionic and mod.install_anesthetic:
		if _count_item("anesthetic") < 1:
			_status.text = "缺少麻醉剂，无法安装。"
			return
		_consume_item("anesthetic", 1)
	_consume_item(mod.id, 1)
	for ing in mod.required_items:
		if ing != null and ing.item_id != "":
			_consume_item(ing.item_id, ing.count)

	var chance := _failure_chance(mod)
	if chance > 0.0 and randf() < chance:
		GameState.profile.stats["mod_failures"] = int(GameState.profile.stats.get("mod_failures", 0)) + 1
		_after_change()
		_status.text = "改造失败：本体与材料已损失（风险 %.0f%%）。" % (chance * 100.0)
		return

	GameState.profile.body_modifications.append(mod.id)
	if mod.post_op_effect_id != "" and mod.post_op_turns > 0:
		TurnService.apply_effect(mod.post_op_effect_id, mod.post_op_turns, mod.id, mod.post_op_magnitude)
	_after_change()
	_status.text = "已安装 %s。术后虚弱 %d 回合。" % [mod.display_name, mod.post_op_turns]


func _failure_chance(mod: BodyModifierData) -> float:
	if mod == null or GameState.profile == null:
		return 0.0
	return clampf(mod.install_risk * GameState.profile.get_difficulty().modification_failure_multiplier, 0.0, 0.95)


func _uninstall(mod: BodyModifierData) -> void:
	if mod == null:
		return
	GameState.profile.body_modifications.erase(mod.id)  # 只移除一个实例
	TurnService.remove_effects_by_source(mod.id)
	var stack := ItemStack.new()
	stack.item = mod
	stack.count = 1
	GameState.profile.stash.append(stack)
	_after_change()
	_status.text = "已卸下 %s，退回仓库。" % mod.display_name


func _after_change() -> void:
	if _base != null and _base.has_method("_reload_backpack_from_profile"):
		_base._reload_backpack_from_profile()
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_refresh()


func _is_installed(mod_id: String) -> bool:
	return GameState.profile != null and GameState.profile.body_modifications.has(mod_id)


func _skill_level(skill_id: String) -> int:
	var skill_system = get_tree().get_first_node_in_group("skill_system")
	if skill_system != null and skill_system.has_method("get_skill_level"):
		return int(skill_system.get_skill_level(skill_id))
	if GameState.profile != null:
		var entry = GameState.profile.skills.get(skill_id, {})
		if typeof(entry) == TYPE_DICTIONARY:
			return int(entry.get("level", 1))
	return 1


func _count_item(item_id: String) -> int:
	if GameState.profile == null:
		return 0
	var total := 0
	for stack in GameState.profile.stash:
		if stack != null and stack.item != null:
			if stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id:
				total += stack.count
	for stack in GameState.profile.backpack:
		if stack != null and stack.item != null:
			if stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id:
				total += stack.count
	return total


func _consume_item(item_id: String, count: int) -> bool:
	if GameState.profile == null or count <= 0:
		return false
	var remaining := count
	for list in [GameState.profile.stash, GameState.profile.backpack]:
		var i := 0
		while i < list.size() and remaining > 0:
			var stack: ItemStack = list[i]
			if stack == null or stack.item == null:
				i += 1
				continue
			if stack.item.id == item_id or ContentRegistry.canonical_id_for_item(stack.item) == item_id:
				var take := mini(stack.count, remaining)
				stack.count -= take
				remaining -= take
				if stack.count <= 0:
					list.remove_at(i)
					continue
			i += 1
	return remaining <= 0


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
