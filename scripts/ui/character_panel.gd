class_name CharacterPanel
extends CanvasLayer

# 角色档案：基地查看等级/技能/身体改造；局内 Tab 只能查看身体改造。
# 操作：
#   Tab  —— 基地：子页→总览，总览→关闭；局内：关闭角色，回到 Tab 面板
#   Esc  —— 关闭角色；局内同时关闭 Tab 面板

const PAGE_OVERVIEW := 0
const PAGE_SKILLS := 1
const PAGE_BODY := 2
const BASE_PAGE_NAMES := ["总览", "技能", "身体改造"]

var _page: int = PAGE_OVERVIEW
var _raid_mode: bool = false
var _nav: HBoxContainer = null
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
	_raid_mode = UiState.is_raid()
	if _raid_mode:
		_page = PAGE_BODY
		_title.text = "身体改造"
		_hint.text = "Tab 返回背包 · Esc 关闭"
		_nav.visible = false
	else:
		_page = PAGE_OVERVIEW
		_title.text = "角色档案"
		_hint.text = "Tab 返回上一级 · Esc 关闭"
		_nav.visible = true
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

	_nav = HBoxContainer.new()
	_nav.add_theme_constant_override("separation", 8)
	vbox.add_child(_nav)
	for i in range(BASE_PAGE_NAMES.size()):
		var button := Button.new()
		button.text = BASE_PAGE_NAMES[i]
		button.custom_minimum_size = Vector2(110, 34)
		button.pressed.connect(_show_page.bind(i))
		_nav.add_child(button)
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
		if _raid_mode:
			close()
		elif _page != PAGE_OVERVIEW:
			_show_page(PAGE_OVERVIEW)
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_page(page: int) -> void:
	if page < 0 or page >= BASE_PAGE_NAMES.size():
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

	if _raid_mode:
		_build_body_mods()
		return
	match _page:
		PAGE_OVERVIEW:
			_build_overview()
		PAGE_SKILLS:
			_build_skills()
		PAGE_BODY:
			_build_body_mods()


func _build_overview() -> void:
	var skills := _skill_entries()
	var installed := _installed_body_mods()
	var available := ContentRegistry.all_body_mods()
	var total_level := _total_level()

	_content.add_child(_label("总等级  %d" % total_level, 30, Color(0.95, 0.88, 0.62)))

	var stats: Dictionary = GameState.profile.stats if GameState.profile != null else {}
	_content.add_child(_label(
		"行动 %d  ·  撤离 %d  ·  击杀 %d" % [
			int(stats.get("raids", 0)), int(stats.get("extractions", 0)), int(stats.get("kills", 0)),
		],
		14, Color(0.78, 0.84, 0.9)
	))

	_content.add_child(HSeparator.new())
	_content.add_child(_label(
		"技能 %d 项   ·   已安装身体改造 %d 个   ·   可用改造 %d 个" % [
			skills.size(), installed.size(), available.size(),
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
	_content.add_child(_label("总等级 %d" % _total_level(), 14, Color(0.95, 0.88, 0.62)))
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


func _build_body_mods() -> void:
	var installed := _installed_body_mods()
	var all_mods := ContentRegistry.all_body_mods()
	_content.add_child(_label("身体变异 / 器官改造", 20, Color(0.55, 0.78, 1.0)))
	_content.add_child(_label("已安装 %d 个 · 可用 %d 个" % [installed.size(), all_mods.size()], 14, Color(0.9, 0.82, 0.55)))
	if not _raid_mode:
		var parent := get_parent()
		if parent != null and parent.get("_medical_terminal") != null:
			var open_terminal := Button.new()
			open_terminal.text = "打开医疗终端"
			open_terminal.custom_minimum_size = Vector2(160, 32)
			open_terminal.pressed.connect(_open_medical_terminal)
			_content.add_child(open_terminal)
	_content.add_child(HSeparator.new())

	_content.add_child(_label("已安装", 18, Color(0.55, 0.88, 0.68)))
	if installed.is_empty():
		_content.add_child(_label("尚未安装身体变异或器官改造。", 14, Color(1, 1, 1, 0.5)))
	else:
		_build_mod_group(installed, true)

	_content.add_child(HSeparator.new())
	_content.add_child(_label("可用改造", 18, Color(0.55, 0.78, 1.0)))
	var installed_ids := {}
	for mod in installed:
		installed_ids[mod.id] = true
	var available: Array[BodyModifierData] = []
	for mod in all_mods:
		if not installed_ids.has(mod.id):
			available.append(mod)
	if available.is_empty():
		_content.add_child(_label("没有更多可用改造。", 13, Color(1, 1, 1, 0.45)))
	else:
		_build_mod_group(available, false)


func _build_mod_group(mods: Array[BodyModifierData], installed: bool) -> void:
	for mod in mods:
		var mark := "■" if installed else "·"
		_content.add_child(_label(
			"%s %s  [%s]" % [mark, mod.display_name, mod.category_name()],
			16, Color(0.82, 0.92, 0.85) if installed else Color(0.82, 0.88, 0.92)
		))
		if mod.description != "":
			_content.add_child(_label("    " + mod.description, 13, Color(1, 1, 1, 0.6)))
		_content.add_child(_label("    " + mod.effect_text(), 13, Color(0.78, 0.82, 0.88)))


# ==================== 数据 ====================

func _installed_body_mods() -> Array[BodyModifierData]:
	var out: Array[BodyModifierData] = []
	if GameState.profile == null:
		return out
	for mod_id in GameState.profile.body_modifications:
		var mod := ContentRegistry.get_body_mod(mod_id)
		if mod != null and not out.has(mod):
			out.append(mod)
	return out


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


func _total_level() -> int:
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


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _open_medical_terminal() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var terminal = parent.get("_medical_terminal")
	if terminal != null and terminal.has_method("open"):
		close()
		terminal.open()


func _close_all() -> void:
	close()
	var parent := get_parent()
	if parent is CanvasLayer and parent.has_method("_close"):
		parent._close()
