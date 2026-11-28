class_name WeaponModPanel
extends CanvasLayer

# 局内武器改装面板：按接口列出已装/可选配件，安装/卸载。
# 配件从玩家背包消耗，卸载退回背包。数据全部走 AttachmentService。

var _player: Node
var _wc: Node
var _slot_index: int = -1

var _title: Label
var _slots_box: VBoxContainer
var _status: Label


func _init(player: Node, wc: Node) -> void:
	_player = player
	_wc = wc
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60


func _ready() -> void:
	_build_ui()
	hide()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title)

	_slots_box = VBoxContainer.new()
	vbox.add_child(_slots_box)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.modulate = Color(1, 1, 1, 0.7)
	vbox.add_child(_status)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close)
	vbox.add_child(close_button)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close()


func open(slot_index: int) -> void:
	if _wc == null or slot_index < 0 or slot_index >= _wc._slots.size():
		return
	var stack: ItemStack = _wc._slots[slot_index]
	if stack == null or not (stack.item is WeaponData):
		return
	_slot_index = slot_index
	_title.text = "改装：" + stack.item.display_name
	_status.text = "配件从背包消耗，卸载时退回背包。"
	_rebuild_slots()
	show()
	UiState.push(self)


func close() -> void:
	hide()
	UiState.remove(self)


func _rebuild_slots() -> void:
	for child in _slots_box.get_children():
		_slots_box.remove_child(child)
		child.queue_free()

	var stack: ItemStack = _wc._slots[_slot_index]
	if stack == null or stack.weapon_state == null:
		return
	var wd := stack.item as WeaponData
	var state := stack.weapon_state

	if not wd.is_modding_available():
		var empty := Label.new()
		empty.text = "这把武器没有开放的改装接口。"
		_slots_box.add_child(empty)
		return

	for slot in wd.get_enabled_mod_slots():
		_build_slot_row(wd, state, slot)


func _build_slot_row(wd: WeaponData, state: WeaponState, slot: WeaponModSlotData) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var name_label := Label.new()
	name_label.text = slot.display_name
	name_label.custom_minimum_size = Vector2(90, 0)
	row.add_child(name_label)

	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var current := AttachmentService.get_installed_in_slot(state, slot.id)
	var selectable: Array[AttachmentData] = _owned_for_slot(slot.id)
	if current != null and not _has(selectable, current):
		selectable.append(current)

	var ids: Array[String] = [""]
	option.add_item("（空）")
	var selected := 0
	for att in selectable:
		var suffix := "（需工作台）" if att.requires_workbench else ""
		option.add_item(att.display_name + suffix)
		ids.append(att.id)
		if current != null and att.id == current.id:
			selected = ids.size() - 1
	option.select(selected)
	option.item_selected.connect(_on_slot_selected.bind(slot.id, ids))

	row.add_child(option)
	_slots_box.add_child(row)


func _owned_for_slot(slot_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	if _player == null or _player.inventory == null:
		return out
	for att in AttachmentService.attachments_for_slot(slot_id):
		if _player.inventory.get_item_data_by_id(att.id) != null:
			out.append(att)
	return out


func _has(list: Array[AttachmentData], att: AttachmentData) -> bool:
	for a in list:
		if a.id == att.id:
			return true
	return false


func _stack_durability_in_inventory(att: AttachmentData) -> float:
	if _player == null or _player.inventory == null or att == null:
		return -1.0
	for stack in _player.inventory.items:
		if stack != null and stack.item == att and stack.count > 0:
			return stack.durability
	return -1.0

func _on_slot_selected(slot_id: String, ids: Array[String], index: int) -> void:
	if _slot_index < 0 or _wc == null:
		return
	var stack: ItemStack = _wc._slots[_slot_index]
	if stack == null or stack.weapon_state == null:
		return
	var wd := stack.item as WeaponData
	var state := stack.weapon_state

	var current := AttachmentService.get_installed_in_slot(state, slot_id)
	var target_id: String = ids[index] if index >= 0 and index < ids.size() else ""
	var target := AttachmentService.get_attachment(target_id) if target_id != "" else null
	if current != null and current.requires_workbench:
		_status.text = "%s 需要工作台，战局内不能拆卸。" % current.display_name
		_rebuild_slots()
		return
	if target != null and target.requires_workbench:
		_status.text = "%s 需要工作台，战局内不能安装。" % target.display_name
		_rebuild_slots()
		return

	# 先卸载当前配件（退回背包，部件磨损跟着物品走）
	if current != null:
		var part_left := AttachmentService.take_part_durability(state, slot_id)
		var removed := AttachmentService.uninstall_group(state, slot_id)
		for att in removed:
			if _player != null and _player.inventory != null:
				var att_stack := ItemStack.new()
				att_stack.item = att
				att_stack.count = 1
				if att.part_max_durability > 0.0 and part_left >= 0.0:
					att_stack.durability = part_left
					part_left = -1.0
				_player.inventory.add_stack(att_stack)

	# 再安装新选择的配件（从背包消耗，继承该物品的磨损）
	if target != null:
		var incoming := _stack_durability_in_inventory(target)
		if AttachmentService.install(wd, state, target, "", incoming):
			if _player != null and _player.inventory != null:
				_player.inventory.remove_item(target.id, 1)
			_status.text = "已安装 %s。" % target.display_name
		else:
			_status.text = "安装失败：接口不兼容或已占用。"
	else:
		_status.text = "已卸下配件。"

	if _wc.has_method("on_attachments_changed"):
		_wc.on_attachments_changed()
	if _player != null and _player.inventory != null:
		_player.inventory.inventory_changed.emit()

	_rebuild_slots()
