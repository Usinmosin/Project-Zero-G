class_name WeaponInfoPanel
extends CanvasLayer

# 塔科夫式武器详情：左侧数据，右侧逐槽改装；右键“查看”直接在这里改枪。
# 支持转接口嵌套：父配件提供 adapter_slot_id，再在内部装一个子配件。

var _stack: ItemStack = null
var _wd: WeaponData = null
var _state: WeaponState = null
var _stats: VBoxContainer = null
var _mods: VBoxContainer = null
var _title: Label = null
var _status: Label = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 45
	_build_ui()
	hide()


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
	var icon := get_node_or_null("Center/Panel/Margin/VBox/Body/VBox/TextureRect") as TextureRect
	if icon != null:
		icon.texture = _wd.icon
	# 场景里通过 down 查找的图标不可靠，直接按名字找
	for n in find_children("WeaponIcon", "TextureRect", true, false):
		(n as TextureRect).texture = _wd.icon
		(n as TextureRect).visible = _wd.icon != null

	_add_stat("类型", _wd.get_class_label())
	_add_stat("原名", _wd.display_name)
	_add_stat("口径", _wd.caliber if _wd.caliber != "" else "—")
	_add_stat("弹匣容量", str(_wd.max_ammo))
	if _wd.is_melee():
		_add_stat("近战伤害", "%.0f" % _wd.melee_damage)
		_add_stat("近战范围", "%.1f 米" % _wd.melee_range)
		_add_stat("攻击间隔", "%.2f 秒" % _wd.fire_rate)
		return
	_add_stat("当前弹匣", "%d / %d" % [_state.magazine_ammo, _wd.max_ammo])
	_add_stat("耐久", "%.0f / %.0f" % [_state.current_durability, _wd.max_durability])
	_add_stat("射击模式", "全自动" if AttachmentService.get_effective_auto_fire(_wd, _state) else "半自动")
	_add_stat("散布", "%.2f°" % _wd.spread_angle)
	var spread_mult := _wd.get_durability_spread_multiplier(_state.current_durability)
	if spread_mult > 1.01:
		_add_stat("耐久散布", "×%.2f" % spread_mult)
	var ammo_id := _state.preferred_ammo_id
	if ammo_id == "":
		ammo_id = _state.loaded_ammo_id
	if ammo_id == "":
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_wd.caliber)
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo != null:
		_add_stat("弹种", ammo.display_name)
		_add_stat("单发伤害", "%.1f" % ammo.damage)
	_add_stat("人机功效", "%.0f / 100" % AttachmentService.get_effective_ergonomics(_wd, _state))
	var recoil := AttachmentService.get_effective_recoil(_wd, _state)
	_add_stat("后坐力", "上抬 %.2f° / 左右 %.2f°" % [recoil.pitch, recoil.yaw])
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
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.075, 0.095, 1.0)
	style.border_color = Color(0.18, 0.22, 0.3, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", style)
	_mods.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	var name_label := Label.new()
	name_label.text = slot_name
	name_label.custom_minimum_size = Vector2(110, 0)
	name_label.add_theme_font_size_override("font_size", 15)
	header.add_child(name_label)
	var current_label := Label.new()
	current_label.text = current.display_name if current != null else "（空）"
	current_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_label.modulate = Color(0.8, 0.85, 0.9) if current != null else Color(1, 1, 1, 0.4)
	header.add_child(current_label)
	if current != null:
		var remove := Button.new()
		remove.text = "卸下"
		remove.pressed.connect(_uninstall.bind(parent_id, slot_id))
		header.add_child(remove)

	if current == null:
		var options := _owned_compatible(slot_id, parent_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ids: Array[String] = [""]
		picker.add_item("（选择配件）")
		for att in options:
			picker.add_item(att.display_name)
			ids.append(att.id)
		row.add_child(picker)
		var install := Button.new()
		install.text = "安装"
		install.disabled = options.is_empty()
		install.pressed.connect(_install.bind("", parent_id, slot_id, picker, ids))
		row.add_child(install)
	elif current.is_adapter():
		var inner := "转接口 · " + _slot_name(current.adapter_slot_id)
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
	if not AttachmentService.install(_wd, _state, att, parent_id):
		_return_to_source(att)
		_status.text = "安装失败。"
		return
	_commit()
	_status.text = "已安装 " + att.display_name


func _uninstall(parent_id: String, slot_id: String) -> void:
	var group := AttachmentService.uninstall_group(_state, slot_id, parent_id)
	if group.is_empty():
		return
	for att in group:
		_return_to_source(att)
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


func _return_to_source(att: AttachmentData) -> void:
	if att == null:
		return
	if UiState.is_raid():
		var player = get_tree().get_first_node_in_group("player")
		if player != null and player.inventory != null:
			if player.inventory.add(att, 1) != 0:
				GameState.profile.stash.append(_stack_of(att))
		return
	if GameState.profile != null:
		GameState.profile.stash.append(_stack_of(att))


func _stack_of(att: AttachmentData) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = att
	stack.count = 1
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
		"muzzle": "枪口", "optic": "瞄具", "grip": "握把",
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


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
