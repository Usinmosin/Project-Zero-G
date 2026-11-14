class_name CharacterPanel
extends CanvasLayer

# 角色档案：等级 / 技能 / 已安装改造。
# 基地和局内 Tab 面板共用一个类，按钮由场景脚本动态创建。
# 操作：
#   Tab  —— 非总览页返回总览；总览页关闭角色档案，回到上一级（仓库/Tab 面板）
#   Esc  —— 关闭角色档案；局内同时关闭 Tab 面板，回到游戏

const PAGE_OVERVIEW := 0
const PAGE_SKILLS := 1
const PAGE_MODS := 2
const PAGE_NAMES := ["总览", "技能", "改造"]

var _page: int = PAGE_OVERVIEW
var _nav_buttons: Array[Button] = []
var _content: VBoxContainer = null
var _title: Label = null
var _hint: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_build_ui()
	hide()


func open() -> void:
	_page = PAGE_OVERVIEW
	_refresh()
	show()


func close() -> void:
	hide()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 620)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.075, 0.98)
	style.border_color = Color(0.25, 0.32, 0.42, 1.0)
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
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_title = Label.new()
	_title.text = "角色档案"
	_title.add_theme_font_size_override("font_size", 26)
	header.add_child(_title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	_hint = Label.new()
	_hint.text = "Tab 返回上一级 · Esc 关闭"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.modulate = Color(1, 1, 1, 0.55)
	header.add_child(_hint)

	vbox.add_child(HSeparator.new())

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	vbox.add_child(nav)
	for i in range(PAGE_NAMES.size()):
		var button := Button.new()
		button.text = PAGE_NAMES[i]
		button.custom_minimum_size = Vector2(110, 34)
		button.pressed.connect(_show_page.bind(i))
		nav.add_child(button)
		_nav_buttons.append(button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close_all()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		if _page != PAGE_OVERVIEW:
			_show_page(PAGE_OVERVIEW)
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_page(page: int) -> void:
	if page < 0 or page >= PAGE_NAMES.size():
		return
	_page = page
	_refresh()


func _refresh() -> void:
	if _content == null:
		return
	for i in range(_nav_buttons.size()):
		var selected := i == _page
		_nav_buttons[i].modulate = Color(1.0, 0.82, 0.35) if selected else Color.WHITE
	for child in _content.get_children():
		child.queue_free()

	match _page:
		PAGE_OVERVIEW:
			_build_overview()
		PAGE_SKILLS:
			_build_skills()
		PAGE_MODS:
			_build_mods()


func _build_overview() -> void:
	var skills := _skill_entries()
	var weapons := _collect_weapons()
	var installed := _count_installed_mods(weapons)
	var total_level := _total_level(skills)

	var level_label := _label("总等级  %d" % total_level, 30, Color(0.95, 0.88, 0.62))
	_content.add_child(level_label)

	var stats: Dictionary = GameState.profile.stats if GameState.profile != null else {}
	_content.add_child(_label(
		"行动 %d  ·  撤离 %d  ·  击杀 %d" % [
			int(stats.get("raids", 0)), int(stats.get("extractions", 0)), int(stats.get("kills", 0)),
		],
		14, Color(0.78, 0.84, 0.9)
	))

	_content.add_child(HSeparator.new())
	_content.add_child(_label(
		"技能 %d 项   ·   持有武器 %d 把   ·   已安装改造 %d 个" % [
			skills.size(), weapons.size(), installed,
		],
		16, Color(0.75, 0.86, 0.95)
	))

	_content.add_child(_label("技能概览", 18, Color(0.55, 0.78, 1.0)))
	var shown := 0
	for entry in skills:
		if shown >= 8:
			break
		var data: SkillData = entry["data"]
		_content.add_child(_label(
			"  %s  Lv.%d / %d" % [data.display_name, int(entry["level"]), data.max_level],
			14, Color(0.82, 0.88, 0.92)
		))
		shown += 1
	if skills.size() > shown:
		_content.add_child(_label("  ……共 %d 项，切到“技能”查看全部" % skills.size(), 12, Color(1, 1, 1, 0.5)))


func _build_skills() -> void:
	var skills := _skill_entries()
	_content.add_child(_label("技能（%d）" % skills.size(), 20, Color(0.55, 0.78, 1.0)))
	_content.add_child(_label("总等级 %d" % _total_level(skills), 14, Color(0.95, 0.88, 0.62)))
	_content.add_child(HSeparator.new())

	for entry in skills:
		var data: SkillData = entry["data"]
		var level: int = int(entry["level"])
		var exp: float = float(entry["exp"])
		var required := _required_exp(data, level)
		var text := "%-16s  Lv.%2d / %2d     经验 %.1f / %.1f" % [
			data.display_name, level, data.max_level, exp, required,
		]
		var color := Color(0.95, 0.88, 0.62) if level >= data.max_level else Color(0.82, 0.88, 0.92)
		_content.add_child(_label(text, 14, color))


func _build_mods() -> void:
	var weapons := _collect_weapons()
	var held := _collect_held_attachments()
	_content.add_child(_label("所有武器改造", 20, Color(0.55, 0.78, 1.0)))
	_content.add_child(_label("已安装 %d 个 · 持有改件 %d 个" % [_count_installed_mods(weapons), int(held["total"])], 14, Color(0.9, 0.82, 0.55)))
	_content.add_child(HSeparator.new())

	var any := false
	for stack in weapons:
		var wd := stack.item as WeaponData
		if wd == null:
			continue
		var state := stack.weapon_state
		var installed: Array[String] = []
		if state != null:
			installed = state.installed_attachments
		_content.add_child(_label("■ %s" % wd.display_name, 17, Color(0.78, 0.88, 1.0)))
		if installed.is_empty():
			_content.add_child(_label("    无已安装改造", 13, Color(1, 1, 1, 0.45)))
			continue
		any = true
		for att_id in installed:
			var att := ContentRegistry.get_item(att_id) as AttachmentData
			var name: String = att.display_name if att != null else String(att_id)
			var slot_name: String = _mod_slot_name(wd, att.slot_id if att != null else "")
			_content.add_child(_label("    %s：%s" % [slot_name, name], 14, Color(0.82, 0.92, 0.85)))
	if not any:
		_content.add_child(_label("没有已安装的改造。", 14, Color(1, 1, 1, 0.5)))

	_content.add_child(HSeparator.new())
	_content.add_child(_label("持有改件", 18, Color(0.55, 0.78, 1.0)))
	if held["names"].is_empty():
		_content.add_child(_label("背包 / 仓库里没有改件。", 13, Color(1, 1, 1, 0.45)))
	else:
		for name_key in held["names"]:
			var name: String = str(name_key)
			_content.add_child(_label("    %s ×%d" % [name, int(held["names"][name])], 14, Color(0.82, 0.88, 0.92)))


# ==================== 数据 ====================

func _skill_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var skill_system = get_tree().get_first_node_in_group("skill_system")
	var saved: Dictionary = GameState.profile.skills if GameState.profile != null else {}
	for data in ContentRegistry.all_skills():
		if data == null:
			continue
		var level := 1
		var exp := 0.0
		if skill_system != null and skill_system.skills.has(data.id):
			var entry: Dictionary = skill_system.skills[data.id]
			level = int(entry.get("level", 1))
			exp = float(entry.get("exp", 0.0))
		elif saved.has(data.id) and typeof(saved[data.id]) == TYPE_DICTIONARY:
			var entry2: Dictionary = saved[data.id]
			level = int(entry2.get("level", 1))
			exp = float(entry2.get("exp", 0.0))
		out.append({"data": data, "level": level, "exp": exp})
	out.sort_custom(func(a, b): return a["data"].id < b["data"].id)
	return out


func _total_level(skills: Array[Dictionary]) -> int:
	var skill_system = get_tree().get_first_node_in_group("skill_system")
	if skill_system != null and skill_system.has_method("get_total_level"):
		return maxi(int(skill_system.get_total_level()), 1)
	if GameState.profile != null:
		var total := 0
		for id in GameState.profile.skills:
			var entry = GameState.profile.skills[id]
			if typeof(entry) == TYPE_DICTIONARY:
				total += int(entry.get("level", 0))
		return maxi(total, 1)
	return 1


func _required_exp(data: SkillData, level: int) -> float:
	return data.base_exp * pow(data.exp_multiplier, maxi(level - 1, 0))


func _collect_weapons() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var seen := {}
	var player = get_tree().get_first_node_in_group("player")
	var wc = get_tree().get_first_node_in_group("weapon_controller")
	if wc != null:
		var wc_slots = wc.get("_slots")
		if wc_slots is Array:
			for stack in wc_slots:
				_add_weapon(out, seen, stack)
	if player != null and player.inventory != null:
		for stack in player.inventory.items:
			_add_weapon(out, seen, stack)
	if GameState.profile != null:
		for stack in GameState.profile.equipped_weapons:
			_add_weapon(out, seen, stack)
		for stack in GameState.profile.stash:
			_add_weapon(out, seen, stack)
		for stack in GameState.profile.backpack:
			_add_weapon(out, seen, stack)
	return out


func _add_weapon(out: Array[ItemStack], seen: Dictionary, stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData):
		return
	var key := int(stack.get_instance_id())
	if seen.has(key):
		return
	seen[key] = true
	out.append(stack)


func _count_installed_mods(weapons: Array[ItemStack]) -> int:
	var total := 0
	for stack in weapons:
		if stack.weapon_state != null:
			total += stack.weapon_state.installed_attachments.size()
	return total


func _collect_held_attachments() -> Dictionary:
	var names := {}
	var total := 0
	var seen := {}
	var player = get_tree().get_first_node_in_group("player")
	var stacks: Array = []
	if player != null and player.inventory != null:
		stacks.append_array(player.inventory.items)
	if GameState.profile != null:
		stacks.append_array(GameState.profile.stash)
		stacks.append_array(GameState.profile.backpack)
	for stack in stacks:
		if stack == null or not (stack.item is AttachmentData):
			continue
		var key := int(stack.get_instance_id())
		if seen.has(key):
			continue
		seen[key] = true
		var name := String(stack.item.display_name)
		names[name] = int(names.get(name, 0)) + maxi(stack.count, 1)
		total += maxi(stack.count, 1)
	return {"names": names, "total": total}


func _mod_slot_name(wd: WeaponData, slot_id: String) -> String:
	for slot in wd.mod_slots:
		if slot != null and slot.id == slot_id:
			return slot.display_name
	return slot_id if slot_id != "" else "接口"


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _close_all() -> void:
	close()
	var parent := get_parent()
	if parent is CanvasLayer and parent.has_method("_close"):
		parent._close()
