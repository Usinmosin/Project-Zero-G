class_name WorkbenchPanel
extends CanvasLayer

# 基地改枪台：可以装卸 requires_workbench = true 的配件。
# 战局内 WeaponModPanel 会拒绝这些配件。

var _base: Node
var _content: VBoxContainer = null
var _status: Label = null
var _weapon_index: int = 0
var _weapons: Array[ItemStack] = []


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
	panel.custom_minimum_size = Vector2(900, 600)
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
	title.text = "改枪台"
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

	var weapon_row := HBoxContainer.new()
	vbox.add_child(weapon_row)
	weapon_row.add_child(_label("武器：", 14, Color(0.78, 0.84, 0.9)))
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(_on_weapon_selected)
	weapon_row.add_child(picker)
	picker.name = "WeaponPicker"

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
	_refresh_weapon_picker()


func _refresh_weapon_picker() -> void:
	var picker := find_child("WeaponPicker", true, false) as OptionButton
	if picker == null:
		return
	picker.clear()
	for stack in _weapons:
		var wd := stack.item as WeaponData
		picker.add_item(wd.display_name if wd != null else "武器")
	if _weapon_index >= 0 and _weapon_index < picker.item_count:
		picker.select(_weapon_index)


func _on_weapon_selected(index: int) -> void:
	_weapon_index = index
	_refresh()


func _refresh() -> void:
	for child in _content.get_children():
		child.queue_free()
	if _status != null:
		_status.text = ""
	_refresh_weapon_picker()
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
		_build_slot(stack, wd, slot)


func _build_slot(stack: ItemStack, wd: WeaponData, slot: WeaponModSlotData) -> void:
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
	picker.item_selected.connect(_on_slot_selected.bind(stack, slot.id, ids))
	row.add_child(picker)
	_content.add_child(row)


func _owned_for_slot(slot_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	for att in AttachmentService.attachments_for_slot(slot_id):
		if _count_item(att.id) > 0:
			out.append(att)
	return out


func _on_slot_selected(index: int, stack: ItemStack, slot_id: String, ids: Array[String]) -> void:
	if stack == null or stack.weapon_state == null:
		return
	var wd := stack.item as WeaponData
	var target_id: String = ids[index] if index >= 0 and index < ids.size() else ""
	var current := AttachmentService.get_installed_in_slot(stack.weapon_state, slot_id)
	var target := AttachmentService.get_attachment(target_id) if target_id != "" else null

	if current != null:
		AttachmentService.uninstall(stack.weapon_state, slot_id)
		_add_to_stash(current)
	if target != null:
		if AttachmentService.install(wd, stack.weapon_state, target):
			_consume_item(target.id, 1)
			_status.text = "已安装 %s。" % target.display_name
		else:
			_status.text = "安装失败：接口不兼容或已占用。"
	else:
		_status.text = "已卸下配件。"
	_after_change()


func _after_change() -> void:
	if _base != null and _base.has_method("_reload_backpack_from_profile"):
		_base._reload_backpack_from_profile()
	if _base != null and _base.has_method("_persist"):
		_base._persist()
	_weapons = _collect_weapons()
	_refresh()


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
	return label
