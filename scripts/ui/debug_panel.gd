extends CanvasLayer

# F1 调试菜单：大面板 + 独立的“获取物品”二级界面。
# 主面板只放测试开关/快捷获取；所有物品按 ItemCatalog 分类放在二级界面。

var _god_toggle: CheckBox = null
var _fly_toggle: CheckBox = null
var _speed_toggle: CheckBox = null
var _status: Label = null

var _item_overlay: Control = null
var _item_scroll: ScrollContainer = null
var _item_list: VBoxContainer = null
var _item_count_label: Label = null
var _item_status: Label = null
var _item_category: String = "all"
var _category_buttons: Dictionary = {}
var _skill_level_buttons: Dictionary = {}
var _skill_rows: VBoxContainer = null


func _ready() -> void:
	add_to_group("debug_panel")
	hide()
	_build_main_panel()
	_build_item_overlay()


# ==================== 主面板 ====================
func _build_main_panel() -> void:
	var box: VBoxContainer = $PanelContainer/VBoxContainer
	box.add_theme_constant_override("separation", 10)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "调试菜单"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint := Label.new()
	hint.text = "F1 / Esc 关闭"
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate = Color(1, 1, 1, 0.5)
	header.add_child(hint)
	box.add_child(header)
	box.add_child(HSeparator.new())

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)

	# 左列：测试开关
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	left.add_child(_section_label("测试开关"))
	_god_toggle = _make_toggle("上帝模式（无敌，敌人无视你）")
	_god_toggle.toggled.connect(_on_god_toggled)
	left.add_child(_god_toggle)
	_fly_toggle = _make_toggle("飞行（无重力 / 穿墙）")
	_fly_toggle.toggled.connect(_on_fly_toggled)
	left.add_child(_fly_toggle)
	_speed_toggle = _make_toggle("加速移动")
	_speed_toggle.toggled.connect(_on_speed_toggled)
	left.add_child(_speed_toggle)
	var fly_hint := Label.new()
	fly_hint.text = "飞行：空格上升，C / 蹲键下降。开关立即生效。"
	fly_hint.add_theme_font_size_override("font_size", 12)
	fly_hint.modulate = Color(1, 1, 1, 0.5)
	left.add_child(fly_hint)

	left.add_child(HSeparator.new())
	left.add_child(_section_label("战斗/场景"))
	var refresh := Button.new()
	refresh.text = "刷新敌人"
	refresh.custom_minimum_size = Vector2(0, 38)
	refresh.pressed.connect(_refresh_enemies)
	left.add_child(refresh)

	left.add_child(HSeparator.new())
	left.add_child(_section_label("技能等级（测试）"))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	left.add_child(presets)
	for preset in [["全部 Lv1", 1], ["全部 Lv4", 4], ["全部 Lv10", 10]]:
		var preset_button := Button.new()
		preset_button.text = str(preset[0])
		preset_button.custom_minimum_size = Vector2(0, 30)
		preset_button.pressed.connect(_set_all_skill_levels.bind(int(preset[1])))
		presets.add_child(preset_button)

	var skill_scroll := ScrollContainer.new()
	skill_scroll.custom_minimum_size = Vector2(0, 150)
	skill_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(skill_scroll)
	_skill_rows = VBoxContainer.new()
	_skill_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_rows.add_theme_constant_override("separation", 2)
	skill_scroll.add_child(_skill_rows)
	_build_skill_rows()

	# 右列：快捷获取 + 进入完整物品库
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)
	right.add_child(_section_label("快捷获取"))
	var quick := GridContainer.new()
	quick.columns = 2
	quick.add_theme_constant_override("h_separation", 8)
	quick.add_theme_constant_override("v_separation", 8)
	right.add_child(quick)
	_add_quick(quick, "9×19mm ×60", "ammo_9x19", 60)
	_add_quick(quick, "7.62×39mm ×60", "ammo_762x39", 60)
	_add_quick(quick, "医疗包 ×2", "medkit", 2)
	_add_quick(quick, "手枪 M9", "pistol_m9", 1)
	_add_quick(quick, "AK 步枪", "rifle_ak", 1)
	_add_quick(quick, "三棱军刺", "melee_sanleng", 1)
	_add_quick(quick, "67式手榴弹 ×2", "type67_grenade", 2)
	_add_quick(quick, "高爆手榴弹 ×1", "he_grenade", 1)
	_add_quick(quick, "EMP 手榴弹 ×1", "emp_grenade", 1)

	var open_items := Button.new()
	open_items.text = "获取物品…（按分类浏览全部物品）"
	open_items.custom_minimum_size = Vector2(0, 52)
	open_items.add_theme_font_size_override("font_size", 16)
	open_items.pressed.connect(open_item_browser)
	right.add_child(open_items)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.modulate = Color(1, 1, 1, 0.65)
	box.add_child(_status)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(0, 38)
	close_button.pressed.connect(close)
	box.add_child(close_button)


func _build_skill_rows() -> void:
	for skill in ContentRegistry.all_skills():
		if skill == null or skill.id == "":
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_label := Label.new()
		name_label.text = skill.display_name
		name_label.custom_minimum_size = Vector2(190, 0)
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.clip_text = true
		row.add_child(name_label)
		var option := OptionButton.new()
		option.custom_minimum_size = Vector2(86, 26)
		option.add_theme_font_size_override("font_size", 12)
		for lv in range(1, 11):
			option.add_item("Lv%d" % lv, lv - 1)
		option.item_selected.connect(_on_skill_level_selected.bind(skill.id))
		row.add_child(option)
		_skill_rows.add_child(row)
		_skill_level_buttons[skill.id] = option
	_refresh_skill_levels()


func _refresh_skill_levels() -> void:
	if _skill_level_buttons.is_empty():
		return
	var provider = get_tree().get_first_node_in_group("skill_system")
	for skill_id in _skill_level_buttons:
		var level := 1
		if provider != null and provider.has_method("get_skill_level"):
			level = int(provider.get_skill_level(str(skill_id)))
		elif GameState.profile != null:
			var entry = GameState.profile.skills.get(str(skill_id), {})
			if typeof(entry) == TYPE_DICTIONARY:
				level = int(entry.get("level", 1))
		var option: OptionButton = _skill_level_buttons[skill_id]
		option.select(clampi(level - 1, 0, 9))


func _on_skill_level_selected(index: int, skill_id: String) -> void:
	_apply_skill_level(skill_id, index + 1, true)


func _set_all_skill_levels(level: int) -> void:
	for skill_id in _skill_level_buttons:
		_apply_skill_level(str(skill_id), level, false)
	_refresh_skill_levels()
	if _status != null:
		_status.text = "所有技能等级已设为 Lv%d。" % level


func _apply_skill_level(skill_id: String, level: int, announce: bool) -> void:
	level = clampi(level, 1, 10)
	var system = get_tree().get_first_node_in_group("skill_system")
	if system != null and system.skills.has(skill_id):
		system.skills[skill_id]["level"] = level
		system.skills[skill_id]["exp"] = 0.0
	if GameState.profile != null:
		var skills: Dictionary = GameState.profile.skills
		var entry = skills.get(skill_id, {})
		if typeof(entry) != TYPE_DICTIONARY:
			entry = {}
		entry["level"] = level
		entry["exp"] = 0.0
		skills[skill_id] = entry
		GameState.profile.skills = skills
	var option: OptionButton = _skill_level_buttons.get(skill_id)
	if option != null:
		option.select(level - 1)
	var wc = get_tree().get_first_node_in_group("weapon_controller")
	if wc != null and wc.has_method("refresh_skill_handling"):
		wc.refresh_skill_handling()
	if announce:
		var data := ContentRegistry.get_skill(skill_id)
		var display := data.display_name if data != null else skill_id
		if _status != null:
			_status.text = "%s 设为 Lv%d（%s）。" % [display, level, SkillEffectService.rank_name(level)]
		EventBus.skill_leveled_up.emit(skill_id, level)


func _section_label(text: String) -> Label:
	var label := Label.new()
	label.text = "—— %s ——" % text
	label.add_theme_font_size_override("font_size", 14)
	label.modulate = Color(0.65, 0.8, 1.0, 0.9)
	return label


func _make_toggle(text: String) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.text = text
	toggle.add_theme_font_size_override("font_size", 14)
	return toggle


func _add_quick(parent: GridContainer, text: String, item_id: String, count: int) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(func() -> void: _give_item(item_id, count))
	parent.add_child(button)


# ==================== 获取物品二级界面 ====================
func _build_item_overlay() -> void:
	_item_overlay = Control.new()
	_item_overlay.name = "ItemBrowser"
	_item_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_item_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_item_overlay.visible = false
	add_child(_item_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_item_overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchors_preset = Control.PRESET_CENTER
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -560
	panel.offset_top = -350
	panel.offset_right = 560
	panel.offset_bottom = 350
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_item_overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "获取物品"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	header.add_child(title)
	_item_count_label = Label.new()
	_item_count_label.add_theme_font_size_override("font_size", 13)
	_item_count_label.modulate = Color(1, 1, 1, 0.55)
	header.add_child(_item_count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := Button.new()
	close.text = "返回 (Esc)"
	close.pressed.connect(close_item_browser)
	header.add_child(close)
	box.add_child(header)

	var categories := HBoxContainer.new()
	categories.add_theme_constant_override("separation", 4)
	box.add_child(categories)
	var group := ButtonGroup.new()
	for entry in ItemCatalog.CATEGORIES:
		var cat_id := str(entry["id"])
		var button := Button.new()
		button.text = str(entry["name"])
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(72, 30)
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(func() -> void: _set_item_category(cat_id))
		categories.add_child(button)
		_category_buttons[cat_id] = button
	_category_buttons["all"].button_pressed = true

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_item_scroll = scroll

	# 物品按分类分组：每组一个标题 + 三列按钮。顺序由 ItemCatalog 决定。
	_item_list = VBoxContainer.new()
	_item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_item_list)

	_item_status = Label.new()
	_item_status.add_theme_font_size_override("font_size", 12)
	_item_status.modulate = Color(1, 1, 1, 0.65)
	box.add_child(_item_status)


func open_item_browser() -> void:
	if _item_overlay == null:
		return
	_item_overlay.visible = true
	_item_overlay.move_to_front()
	_set_item_category(_item_category)


func close_item_browser() -> void:
	if _item_overlay != null:
		_item_overlay.visible = false


# 当前过滤后显示的物品按钮数量（测试 / 工具用，不依赖内部分组结构）
func get_item_button_count() -> int:
	var count := 0
	if _item_list == null:
		return count
	for child in _item_list.get_children():
		if child is GridContainer:
			count += child.get_child_count()
	return count


func _set_item_category(cat_id: String) -> void:
	_item_category = cat_id
	if _category_buttons.has(cat_id):
		(_category_buttons[cat_id] as Button).button_pressed = true
	_refresh_item_list()


# 全部物品按 ItemCatalog 的分类顺序分组，组内按名称。分类按钮只负责过滤。
func _refresh_item_list() -> void:
	if _item_list == null:
		return
	for child in _item_list.get_children():
		_item_list.remove_child(child)
		child.queue_free()

	var all_items := ContentRegistry.get_all_items()
	var order := ItemCatalog.build_item_order(all_items, _item_category, "category")

	var counts: Dictionary = {}
	for index in order:
		var cat := ItemCatalog.category_of(all_items[index])
		counts[cat] = int(counts.get(cat, 0)) + 1

	var current_category := ""
	var grid: GridContainer = null
	var first_section := true
	for index in order:
		var item := all_items[index]
		var cat := ItemCatalog.category_of(item)
		if cat != current_category:
			current_category = cat
			if not first_section:
				_item_list.add_child(HSeparator.new())
			first_section = false
			_item_list.add_child(_make_category_header(cat, int(counts.get(cat, 0))))
			grid = _make_item_grid()
			_item_list.add_child(grid)
		if grid != null:
			_add_item_button(grid, item)

	if order.is_empty():
		var empty := Label.new()
		empty.text = "该分类暂无物品。"
		empty.add_theme_font_size_override("font_size", 14)
		empty.modulate = Color(1, 1, 1, 0.55)
		_item_list.add_child(empty)

	if _item_count_label != null:
		_item_count_label.text = "  %d / %d 件" % [order.size(), all_items.size()]
	if _item_status != null:
		_item_status.text = "点击物品放入背包；武器会带满弹匣、满耐久。"
	if _item_scroll != null:
		_item_scroll.scroll_vertical = 0


func _make_category_header(cat_id: String, count: int) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = ItemCatalog.category_name(cat_id)
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", ItemCatalog.category_color(cat_id))
	header.add_child(title)
	var count_label := Label.new()
	count_label.text = "%d 件" % count
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.modulate = Color(1, 1, 1, 0.45)
	header.add_child(count_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	return header


func _make_item_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	return grid


func _add_item_button(grid: GridContainer, item: ItemData) -> void:
	var button := Button.new()
	button.text = item.display_name
	var tip := item.description if item.description != "" else item.display_name
	button.tooltip_text = "%s\nID: %s" % [tip, ContentRegistry.canonical_id_for_item(item)]
	button.custom_minimum_size = Vector2(330, 44)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if item.icon != null:
		button.icon = item.icon
		button.add_theme_constant_override("icon_max_width", 20)
	var count := _default_spawn_count(item)
	var item_id := ContentRegistry.canonical_id_for_item(item)
	button.pressed.connect(func() -> void: _give_item(item_id, count))
	grid.add_child(button)


func _default_spawn_count(item: ItemData) -> int:
	if item == null:
		return 1
	if item.max_stack > 1:
		return mini(item.max_stack, 60)
	return 1


# ==================== 开关 / 动作 ====================
func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _on_god_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_god_mode"):
		player.set_god_mode(pressed)


func _on_fly_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_flying"):
		player.set_flying(pressed)


func _on_speed_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_debug_speed"):
		player.set_debug_speed(pressed)


func _refresh_enemies() -> void:
	var session = get_tree().get_first_node_in_group("raid_session")
	if session != null and session.has_method("refresh_enemies"):
		session.refresh_enemies()
	_set_status("已刷新敌人。")


func open() -> void:
	_sync_toggles()
	_refresh_skill_levels()
	show()
	UiState.push(self)


func close() -> void:
	close_item_browser()
	hide()
	UiState.remove(self)


func _sync_toggles() -> void:
	var player := _player()
	if player == null:
		return
	if _god_toggle != null:
		_god_toggle.set_pressed_no_signal(player.is_god_mode() if player.has_method("is_god_mode") else false)
	if _fly_toggle != null:
		_fly_toggle.set_pressed_no_signal(player.is_flying() if player.has_method("is_flying") else false)
	if _speed_toggle != null:
		_speed_toggle.set_pressed_no_signal(player.is_debug_speed() if player.has_method("is_debug_speed") else false)


func _input(event: InputEvent) -> void:
	if _item_overlay != null and _item_overlay.visible and event.is_action_pressed("ui_cancel"):
		close_item_browser()
		get_viewport().set_input_as_handled()


# 使用 ContentRegistry 查物品并塞进背包
func _give_item(item_id: String, count: int) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		_set_status("没找到玩家或背包。")
		return false

	var item_data: ItemData = ContentRegistry.get_item(item_id)
	if item_data == null:
		_set_status("找不到物品 ID：%s" % item_id)
		return false

	var w_state: WeaponState = null
	if item_data is WeaponData:
		w_state = WeaponState.new()
		w_state.magazine_ammo = (item_data as WeaponData).max_ammo
		w_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber((item_data as WeaponData).caliber)
		w_state.current_durability = (item_data as WeaponData).max_durability

	var result: int = player.inventory.add(item_data, count, w_state)
	if result == 0:
		_set_status("已获得 %s ×%d" % [item_data.display_name, count])
		return true
	_set_status("背包满了，无法获得：%s ×%d" % [item_data.display_name, count])
	return false


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text
	if _item_status != null and _item_overlay != null and _item_overlay.visible:
		_item_status.text = text
