class_name WeaponInfoPanel
extends InfoPanelBase

# 塔科夫式武器详情：左侧数据，右侧逐槽改装；右键“查看”直接在这里改枪。
# 支持转接口嵌套：父配件提供 adapter_slot_id，再在内部装一个子配件。
# 改枪体验：配件库里的配件可以直接拖到接口上；拖拽时兼容=绿、不兼容=红。


# 接口卡片：自己就是拖拽投放目标
class SlotDropCard extends PanelContainer:
	var panel = null
	var parent_id: String = ""
	var slot_id: String = ""

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return panel != null and panel._can_drop_on_slot(data, parent_id, slot_id)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if panel != null:
			panel._drop_on_slot(data, parent_id, slot_id)


# 配件库里的配件按钮：拖拽源
class TrayChip extends Button:
	var panel = null
	var attachment: AttachmentData = null

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if panel == null or attachment == null:
			return null
		return panel._make_chip_drag_data(self, attachment)

var _stack: ItemStack = null
var _wd: WeaponData = null
var _state: WeaponState = null
var _stats: VBoxContainer = null
var _mods: VBoxContainer = null
var _title: Label = null
var _status: Label = null
var _tray: HFlowContainer = null
var _slot_entries: Array[Dictionary] = []
var _drag_att: AttachmentData = null

# 拖拽高亮配色
const SLOT_BORDER := Color(0.18, 0.22, 0.3, 1.0)
const INNER_BORDER := Color(0.28, 0.55, 0.64, 1.0)
const OK_BORDER := Color(0.35, 0.85, 0.5, 1.0)
const BAD_BORDER := Color(0.9, 0.32, 0.3, 1.0)


func _init() -> void:
	layer = 45
	_build_ui()
	_init_panel_base()


func open(stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData):
		return
	_stack = stack
	_wd = stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	_state = stack.weapon_state
	show()
	if UiState.is_raid():
		UiState.push(self)
	_refresh()


func close() -> void:
	hide()
	if _stack != null:
		UiState.remove(self)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") and not UiState.is_raid():
		close()
		get_viewport().set_input_as_handled()


# 拖拽过程中实时给所有接口上色：绿=可装，红=不兼容
func _process(_delta: float) -> void:
	if not visible:
		return
	var att: AttachmentData = null
	if get_viewport().gui_is_dragging():
		att = _attachment_from_drag(get_viewport().gui_get_drag_data())
	if att != _drag_att:
		_drag_att = att
		_refresh_slot_highlights()


# ==================== 配件库（拖拽源）====================
func _refresh_tray() -> void:
	if _tray == null:
		return
	_clear_children(_tray)
	for entry in _owned_attachments():
		var att: AttachmentData = entry.get("att")
		if att == null:
			continue
		_tray.add_child(_make_tray_chip(att, int(entry.get("count", 1))))
	if _tray.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "（背包 / 仓库里没有配件）"
		empty.modulate = Color(1, 1, 1, 0.4)
		empty.add_theme_font_size_override("font_size", 12)
		_tray.add_child(empty)


func _owned_attachments() -> Array[Dictionary]:
	var counts := {}
	var order: Array[String] = []
	for stack in _source_stacks():
		if stack == null or not (stack.item is AttachmentData):
			continue
		var id: String = stack.item.id
		if not counts.has(id):
			counts[id] = 0
			order.append(id)
		counts[id] += maxi(int(stack.count), 1)
	order.sort()
	var out: Array[Dictionary] = []
	for id in order:
		var att := ContentRegistry.get_item(id) as AttachmentData
		if att != null:
			out.append({"att": att, "count": int(counts[id])})
	return out


func _make_tray_chip(att: AttachmentData, count: int) -> Control:
	var chip := TrayChip.new()
	chip.name = "Chip_" + att.id
	chip.panel = self
	chip.attachment = att
	chip.text = att.display_name + (" ×%d" % count if count > 1 else "")
	chip.custom_minimum_size = Vector2(118, 30)
	chip.add_theme_font_size_override("font_size", 12)
	chip.tooltip_text = "%s\n接口：%s%s" % [
		att.description,
		_slot_name(att.slot_id),
		"（转接口）" if att.is_adapter() else "",
	]
	if not _fits_anywhere(att):
		chip.add_theme_color_override("font_color", BAD_BORDER)
		chip.tooltip_text += "\n这把武器上没有可用接口（可能需要先装转接口）。"
	return chip


func _make_chip_drag_data(chip: Control, att: AttachmentData) -> Dictionary:
	var preview := Label.new()
	preview.text = "  %s  " % att.display_name
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	if chip != null and is_instance_valid(chip):
		chip.set_drag_preview(preview)
	return _drag_data_for(att)


# 拖拽数据（测试可直接调用）
func _drag_data_for(att: AttachmentData) -> Dictionary:
	return {"source": "attachment_tray", "attachment_id": att.id, "stack": _stack_of(att)}


func _attachment_from_drag(data: Variant) -> AttachmentData:
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var stack = data.get("stack")
	if stack is ItemStack and stack.item is AttachmentData:
		return stack.item as AttachmentData
	return null


# 这个配件在这把武器上有没有能装的接口（含已装转接口的内部槽）
func _fits_anywhere(att: AttachmentData) -> bool:
	for entry in _slot_entries:
		if _can_install_here(att, str(entry.get("parent_id", "")), str(entry.get("slot_id", ""))):
			return true
	return false


# 让卡片里的按钮/下拉也能把拖拽转给所属接口，避免“拖到卡片中间没反应”
func _enable_card_drop(control: Control, parent_id: String, slot_id: String) -> void:
	control.set_drag_forwarding(
		Callable(),
		func(_pos: Vector2, data: Variant) -> bool: return _can_drop_on_slot(data, parent_id, slot_id),
		func(_pos: Vector2, data: Variant) -> void: _drop_on_slot(data, parent_id, slot_id),
	)


# ==================== 拖拽投放 ====================
func _can_drop_on_slot(data: Variant, parent_id: String, slot_id: String) -> bool:
	var att := _attachment_from_drag(data)
	return att != null and _can_install_here(att, parent_id, slot_id)


func _can_install_here(att: AttachmentData, parent_id: String, slot_id: String) -> bool:
	if att == null or att.slot_id != slot_id:
		return false
	if AttachmentService.get_installed_in_slot(_state, slot_id, parent_id) != null:
		return false
	return _attachment_allowed_in_ui(att, parent_id)


func _drop_on_slot(data: Variant, parent_id: String, slot_id: String) -> void:
	var att := _attachment_from_drag(data)
	if att == null:
		_status.text = "只能放武器配件。"
		return
	if not _can_install_here(att, parent_id, slot_id):
		_status.text = "%s 装不到这个接口。" % att.display_name
		return
	if not _remove_from_source(att.id):
		_status.text = "背包/仓库里找不到这个配件。"
		return
	if not AttachmentService.install(_wd, _state, att, parent_id, _source_durability(att.id)):
		_return_to_source(att)
		_status.text = "安装失败。"
		return
	_commit()
	_status.text = "已安装 " + att.display_name


func _refresh_slot_highlights() -> void:
	for entry in _slot_entries:
		var card = entry.get("card")
		if card == null or not is_instance_valid(card):
			continue
		var style: StyleBoxFlat = entry.get("style")
		if style == null:
			continue
		var inner := bool(entry.get("inner", false))
		if _drag_att == null:
			style.border_color = INNER_BORDER if inner else SLOT_BORDER
			style.set_border_width_all(2 if inner else 1)
		else:
			var ok := _can_install_here(_drag_att, str(entry.get("parent_id", "")), str(entry.get("slot_id", "")))
			style.border_color = OK_BORDER if ok else BAD_BORDER
			style.set_border_width_all(2)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1120, 700)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.07, 0.99)
	style.border_color = Color(0.28, 0.32, 0.4, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	UiSkin.style_title(_title)
	header.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint := Label.new()
	hint.text = "右键/查看 → 改装    Esc 关闭"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.5)
	header.add_child(hint)
	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	root.add_child(HSeparator.new())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	var icon := TextureRect.new()
	icon.name = "WeaponIcon"
	icon.custom_minimum_size = Vector2(380, 150)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(icon)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(left_scroll)
	_stats = VBoxContainer.new()
	_stats.name = "Stats"
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats.add_theme_constant_override("separation", 4)
	left_scroll.add_child(_stats)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	body.add_child(right)
	var mods_title := Label.new()
	mods_title.text = "改装"
	mods_title.add_theme_font_size_override("font_size", 20)
	right.add_child(mods_title)

	var tray_title := Label.new()
	tray_title.text = "配件库（拖到下方接口；红=不兼容，绿=可装）"
	tray_title.add_theme_font_size_override("font_size", 12)
	tray_title.modulate = Color(1, 1, 1, 0.55)
	right.add_child(tray_title)
	var tray_scroll := ScrollContainer.new()
	tray_scroll.custom_minimum_size = Vector2(0, 78)
	tray_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(tray_scroll)
	_tray = HFlowContainer.new()
	_tray.name = "AttachmentTray"
	_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray.add_theme_constant_override("h_separation", 6)
	_tray.add_theme_constant_override("v_separation", 6)
	tray_scroll.add_child(_tray)

	right.add_child(HSeparator.new())
	var mods_scroll := ScrollContainer.new()
	mods_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mods_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(mods_scroll)
	_mods = VBoxContainer.new()
	_mods.name = "Mods"
	_mods.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mods.add_theme_constant_override("separation", 6)
	mods_scroll.add_child(_mods)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.modulate = Color(0.8, 0.9, 0.85)
	root.add_child(_status)


func _refresh() -> void:
	if _wd == null:
		return
	_title.text = _stack.get_display_name()
	if _stack.weapon_state != null and _stack.weapon_state.custom_name.strip_edges() != "":
		_title.text = _stack.get_display_name() + "（原名：" + _wd.display_name + "）"
	_status.text = ""
	_clear_children(_stats)
	_clear_children(_mods)
	_slot_entries.clear()
	var icon := get_node_or_null("Center/Panel/Margin/VBox/Body/VBox/TextureRect") as TextureRect
	if icon != null:
		icon.texture = _wd.icon
	# 场景里通过 down 查找的图标不可靠，直接按名字找
	for n in find_children("WeaponIcon", "TextureRect", true, false):
		(n as TextureRect).texture = _wd.icon
		(n as TextureRect).visible = _wd.icon != null

	_add_stat("类型", AttachmentService.class_label(_wd, _state))
	_add_stat("原名", _wd.display_name)
	for row in WeaponStatFormatter.core_rows(_wd, _state, {
		"include_ammo_name": true,
		"use_effective_ergonomics": true,
		"use_effective_recoil": true,
	}):
		_add_stat(row["label"], row["value"])
	if _wd.is_melee():
		return
	var aim_fov := AttachmentService.get_effective_aim_fov(_wd, _state)
	if aim_fov < _wd.aim_fov - 0.1:
		_add_stat("瞄准 FOV", "%.0f（倍镜）" % aim_fov)
	_add_stat("改装后弹匣", str(AttachmentService.get_effective_mag_capacity(_wd, _state)))

	var installed := AttachmentService.get_installed(_state)
	if not installed.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for att in installed:
			names.append(att.display_name)
		_add_stat("已装配件", "、".join(names))
	for slot in _wd.get_enabled_mod_slots():
		var att := AttachmentService.get_installed_in_slot(_state, slot.id)
		_add_stat("插槽·" + slot.display_name, att.display_name if att != null else "空")

	_build_mods()
	_refresh_tray()
	_refresh_slot_highlights()
	if _wd.get_enabled_mod_slots().is_empty():
		var label := Label.new()
		label.text = "这把武器没有开放改装接口。"
		label.modulate = Color(1, 1, 1, 0.5)
		_mods.add_child(label)


func _build_mods() -> void:
	for slot in _wd.get_enabled_mod_slots():
		_build_slot_row("", slot.id, slot.display_name)


func _build_slot_row(parent_id: String, slot_id: String, slot_name: String) -> void:
	var current := AttachmentService.get_installed_in_slot(_state, slot_id, parent_id)
	var is_inner := parent_id != ""
	var card := SlotDropCard.new()
	card.panel = self
	card.parent_id = parent_id
	card.slot_id = slot_id
	card.name = "Slot_%s_%s" % [slot_id, parent_id if parent_id != "" else "root"]
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 1.0) if is_inner else Color(0.065, 0.075, 0.095, 1.0)
	style.border_color = INNER_BORDER if is_inner else SLOT_BORDER
	style.set_border_width_all(2 if is_inner else 1)
	style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", style)
	if is_inner:
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left", 18)
		indent.add_child(card)
		_mods.add_child(indent)
	else:
		_mods.add_child(card)
	_slot_entries.append({
		"card": card, "style": style, "slot_id": slot_id,
		"parent_id": parent_id, "inner": is_inner,
	})

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(header)
	var name_label := Label.new()
	name_label.text = slot_name
	name_label.custom_minimum_size = Vector2(110, 0)
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(name_label)
	var current_label := Label.new()
	current_label.text = current.display_name if current != null else "（空）"
	current_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_label.modulate = Color(0.8, 0.85, 0.9) if current != null else Color(1, 1, 1, 0.4)
	current_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(current_label)
	if current != null:
		var remove := Button.new()
		remove.text = "卸下"
		remove.pressed.connect(_uninstall.bind(parent_id, slot_id))
		_enable_card_drop(remove, parent_id, slot_id)
		header.add_child(remove)

	if current == null:
		var options := _owned_compatible(slot_id, parent_id)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ids: Array[String] = [""]
		picker.add_item("（选择配件）")
		for att in options:
			picker.add_item(att.display_name)
			ids.append(att.id)
		_enable_card_drop(picker, parent_id, slot_id)
		row.add_child(picker)
		var install := Button.new()
		install.text = "安装"
		install.disabled = options.is_empty()
		install.pressed.connect(_install.bind("", parent_id, slot_id, picker, ids))
		_enable_card_drop(install, parent_id, slot_id)
		row.add_child(install)
	elif current.is_adapter():
		var inner := "└ 内部 · " + _slot_name(current.adapter_slot_id)
		_build_slot_row(current.id, current.adapter_slot_id, inner)


func _owned_compatible(slot_id: String, parent_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	var seen := {}
	for stack in _source_stacks():
		if stack == null or not (stack.item is AttachmentData):
			continue
		var att := stack.item as AttachmentData
		if seen.has(att.id):
			continue
		seen[att.id] = true
		if att.fits_slot(slot_id) == false:
			continue
		if not _attachment_allowed_in_ui(att, parent_id):
			continue
		out.append(att)
	out.sort_custom(func(a: AttachmentData, b: AttachmentData): return a.display_name < b.display_name)
	return out


func _attachment_allowed_in_ui(att: AttachmentData, parent_id: String) -> bool:
	if att == null:
		return false
	if UiState.is_raid() and att.requires_workbench:
		return false
	if att.required_skill_id != "" and att.required_skill_level > 0:
		if _skill_level(att.required_skill_id) < att.required_skill_level:
			return false
	return AttachmentService.can_install(_wd, _state, att, parent_id)


func _install(_unused: String, parent_id: String, slot_id: String, picker: OptionButton, ids: Array[String]) -> void:
	var index := picker.selected
	if index < 0 or index >= ids.size() or ids[index] == "":
		return
	if AttachmentService.get_installed_in_slot(_state, slot_id, parent_id) != null:
		_status.text = "该接口已经有配件，先卸下。"
		return
	var att := ContentRegistry.get_item(ids[index]) as AttachmentData
	if att == null or not _attachment_allowed_in_ui(att, parent_id):
		_status.text = "配件不兼容或未满足条件。"
		return
	if not _remove_from_source(att.id):
		_status.text = "背包/仓库里找不到这个配件。"
		return
	if not AttachmentService.install(_wd, _state, att, parent_id, _source_durability(att.id)):
		_return_to_source(att)
		_status.text = "安装失败。"
		return
	_commit()
	_status.text = "已安装 " + att.display_name


func _uninstall(parent_id: String, slot_id: String) -> void:
	var part_left := AttachmentService.take_part_durability(_state, slot_id)
	var group := AttachmentService.uninstall_group(_state, slot_id, parent_id)
	if group.is_empty():
		return
	for att in group:
		var att_dur := part_left if att.part_max_durability > 0.0 and part_left >= 0.0 else -1.0
		if att_dur >= 0.0:
			part_left = -1.0
		_return_to_source(att, att_dur)
	_commit()
	_status.text = "已卸下 %d 个配件。" % group.size()


func _source_stacks() -> Array:
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		return player.inventory.items if player != null and player.inventory != null else []
	if GameState.profile == null:
		return []
	var out: Array = []
	out.append_array(GameState.profile.stash)
	out.append_array(GameState.profile.backpack)
	return out


func _remove_from_source(att_id: String) -> bool:
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		return player != null and player.inventory != null and player.inventory.remove_item(att_id, 1)
	if GameState.profile == null:
		return false
	for list in [GameState.profile.stash, GameState.profile.backpack]:
		for i in range(list.size()):
			var stack: ItemStack = list[i]
			if stack != null and stack.item != null and stack.item.id == att_id:
				stack.count -= 1
				if stack.count <= 0:
					list.remove_at(i)
				return true
	return false


func _return_to_source(att: AttachmentData, durability: float = -1.0) -> void:
	if att == null:
		return
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		if player != null and player.inventory != null:
			if player.inventory.add_stack(_stack_of(att, durability)) != 0:
				GameState.profile.stash.append(_stack_of(att, durability))
		return
	if GameState.profile != null:
		GameState.profile.stash.append(_stack_of(att, durability))


# 安装前找出这件配件在来源里的磨损，安装后继续沿用
func _source_durability(att_id: String) -> float:
	var lists: Array = []
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		if player != null and player.inventory != null:
			lists.append(player.inventory.items)
	elif GameState.profile != null:
		lists.append(GameState.profile.stash)
		lists.append(GameState.profile.backpack)
	for list in lists:
		for stack in list:
			if stack != null and stack.item != null and stack.item.id == att_id and stack.count > 0:
				return stack.durability
	return -1.0

func _stack_of(att: AttachmentData, durability: float = -1.0) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = att
	stack.count = 1
	if durability >= 0.0:
		stack.durability = durability
	return stack


func _commit() -> void:
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		if player != null and player.inventory != null:
			player.inventory.inventory_changed.emit()
	else:
		var base = get_tree().current_scene
		if base != null and base.has_method("_persist"):
			base._persist()
		if base != null and base.has_method("_refresh_all"):
			base._refresh_all()
	_refresh()


func _skill_level(skill_id: String) -> int:
	if GameState.profile != null:
		var entry = GameState.profile.skills.get(skill_id, {})
		if typeof(entry) == TYPE_DICTIONARY:
			return int(entry.get("level", 1))
	return 1


func _slot_name(id: String) -> String:
	var names := {
		"muzzle": "枪口", "barrel": "枪管", "optic": "瞄具", "grip": "握把",
		"magazine": "弹匣", "stock": "枪托", "fire_control": "连发组件",
	}
	return names.get(id, id)


func _add_stat(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(110, 0)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.modulate = Color(1, 1, 1, 0.55)
	row.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.add_theme_font_size_override("font_size", 14)
	row.add_child(value_label)
	_stats.add_child(row)


