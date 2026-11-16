extends CanvasLayer

# 局内 Tab 面板：装备（武器 + 服装/护甲）和背包放在一起。
# 武器槽只展示；背包里的武器双击可以装备。打开时暂停游戏。

@onready var _list: ItemList = %BackpackList
@onready var _capacity_label: Label = %CapacityLabel
@onready var _weapon_slots_row: HBoxContainer = %WeaponSlots
@onready var _gear_slots_row: HBoxContainer = %GearSlots
@onready var _btn_unequip: Button = %Btn_Unequip
@onready var _btn_close: Button = %Btn_Close
@onready var _panel: PanelContainer = $Center/Panel
@onready var _vbox: VBoxContainer = $Center/Panel/Margin/VBox

const WEAPON_SLOT_SCENE := preload("res://scenes/ui/weapon_slot.tscn")
const GEAR_SLOT_SCENE := preload("res://scenes/ui/gear_slot.tscn")
const PICKUP_SCENE := preload("res://scenes/entities/pickup_item.tscn")

var _player: Node = null
var _wc: Node = null
var _equipment: EquipmentComponent = null
var _weapon_slots: Array = []
var _gear_views: Dictionary = {}
var _mod_panel: WeaponModPanel = null
var _drag_catcher: ItemDragCatcher = null
var _hotkey_menu: PopupMenu = null
var _hotkey_slot: int = -1
var _character_panel: CharacterPanel = null
var _health_box: VBoxContainer = null
var _skills_box: VBoxContainer = null
var _mods_box: VBoxContainer = null
var _log_box: VBoxContainer = null
var _info_overlay: Control = null
var _info_title: Label = null
var _info_host: VBoxContainer = null
var _info_page: String = ""
var _quick_menu: PopupMenu = null
var _quick_bind_index: int = -1
var _quick_bind_slot: int = -1
var _active_container: ItemStack = null
var _container_tabs: HBoxContainer = null
var _container_proxy: GearContainerProxy = null
var _container_picker: PopupMenu = null
var _store_targets: Array = []
var _store_item_index: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("inventory_panel")
	hide()
	_btn_unequip.pressed.connect(_on_unequip_pressed)
	_btn_close.pressed.connect(_close)
	_list.item_clicked.connect(_on_list_item_clicked)
	_character_panel = CharacterPanel.new()
	add_child(_character_panel)
	_redesign_layout()
	_quick_menu = PopupMenu.new()
	_quick_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_quick_menu)
	_quick_menu.id_pressed.connect(_on_quick_bind_selected)
	if not GameLog.entry_added.is_connected(_on_game_log_entry):
		GameLog.entry_added.connect(_on_game_log_entry)


func _redesign_layout() -> void:
	# 高度收窄，避免遮住底部快捷栏
	_panel.custom_minimum_size = Vector2(1180, 548)
	var header := _vbox.get_node("Header") as HBoxContainer
	var equipment := _vbox.get_node("EquipmentRow") as HBoxContainer
	var backpack_header := _vbox.get_node("BackpackHeader") as HBoxContainer
	var backpack_scroll := _vbox.get_node("BackpackScroll") as ScrollContainer
	var buttons := _vbox.get_node("Buttons") as HBoxContainer

	var keep := [header, equipment, backpack_header, backpack_scroll, buttons]
	for child in _vbox.get_children():
		if child in keep:
			if child != header:
				_vbox.remove_child(child)
			continue
		_vbox.remove_child(child)
		child.queue_free()

	var hint := header.get_node_or_null("Hint") as Label
	if hint != null:
		hint.text = "Tab 关闭 · 左侧装备/健康 · 右侧背包 · 顶部技能/改造/日志 · 右键绑定快捷栏"
	var title := header.get_node_or_null("Title") as Label
	if title != null:
		title.text = "装备 / 背包"

	# 左侧：装备 + 健康状态（可滚动）
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	_vbox.add_child(body)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(520, 250)
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 1.2
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left)
	left.add_child(equipment)
	var health_title := Label.new()
	health_title.text = "健康状态"
	health_title.add_theme_font_size_override("font_size", 16)
	left.add_child(health_title)
	_health_box = VBoxContainer.new()
	_health_box.add_theme_constant_override("separation", 3)
	left.add_child(_health_box)

	# 右侧：背包
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	body.add_child(right)
	right.add_child(backpack_header)
	_container_tabs = HBoxContainer.new()
	_container_tabs.name = "ContainerTabs"
	_container_tabs.add_theme_constant_override("separation", 4)
	right.add_child(_container_tabs)
	backpack_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(backpack_scroll)

	# 顶部：只放小按钮，详细信息点开二级界面
	var tabs_row := HBoxContainer.new()
	tabs_row.name = "InfoTabs"
	tabs_row.add_theme_constant_override("separation", 6)
	header.add_child(tabs_row)
	header.move_child(tabs_row, 1)
	for entry in [["技能", "skills"], ["改造情况", "body"], ["日志", "log"]]:
		var tab_button := Button.new()
		tab_button.text = str(entry[0])
		tab_button.custom_minimum_size = Vector2(0, 26)
		tab_button.add_theme_font_size_override("font_size", 12)
		tab_button.pressed.connect(_open_info_page.bind(str(entry[1])))
		tabs_row.add_child(tab_button)

	_vbox.add_child(buttons)
	_btn_unequip.text = "卸下当前手持"
	_btn_close.text = "关闭"
	_build_info_overlay()


func _build_info_overlay() -> void:
	var overlay := Control.new()
	overlay.name = "InfoOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	add_child(overlay)
	_info_overlay = overlay

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 500)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.075, 0.99)
	style.border_color = Color(0.28, 0.33, 0.42, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	_info_title = Label.new()
	_info_title.add_theme_font_size_override("font_size", 20)
	head.add_child(_info_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(72, 28)
	close_button.pressed.connect(_close_info_page)
	head.add_child(close_button)

	box.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_info_host = VBoxContainer.new()
	_info_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_host.add_theme_constant_override("separation", 3)
	scroll.add_child(_info_host)

	_skills_box = _make_page("技能")
	_mods_box = _make_page("改造情况")
	_log_box = _make_page("日志")


func _make_page(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = title
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.visible = false
	_info_host.add_child(box)
	return box


func _open_info_page(page: String) -> void:
	if _info_overlay == null:
		return
	_info_page = page
	_refresh_tabs()
	match page:
		"skills":
			_info_title.text = "技能"
		"body":
			_info_title.text = "改造情况"
		"log":
			_info_title.text = "日志"
	_info_overlay.visible = true


func _close_info_page() -> void:
	if _info_overlay != null:
		_info_overlay.visible = false
	_info_page = ""


func open() -> void:
	_open()


func close() -> void:
	_close()


func _open() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_wc = get_tree().get_first_node_in_group("weapon_controller")
	if _player == null or _wc == null:
		return

	_equipment = _player.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if _mod_panel == null:
		_mod_panel = WeaponModPanel.new(_player, _wc)
		add_child(_mod_panel)
	show()
	if _drag_catcher == null:
		_drag_catcher = ItemDragCatcher.new()
		add_child(_drag_catcher)
		move_child(_drag_catcher, 1)
		_drag_catcher.dropped.connect(_on_drag_catcher_dropped)
	_drag_catcher.panel_rect = _panel.get_global_rect()
	if _hotkey_menu == null:
		_hotkey_menu = PopupMenu.new()
		_hotkey_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_hotkey_menu)
		_hotkey_menu.id_pressed.connect(_on_hotkey_selected)
	if not _wc.hotkeys_changed.is_connected(_on_hotkeys_changed):
		_wc.hotkeys_changed.connect(_on_hotkeys_changed)
	UiState.push(self)

	_build_slots()
	_refresh_all()

	if not _player.inventory.inventory_changed.is_connected(_on_inventory_changed):
		_player.inventory.inventory_changed.connect(_on_inventory_changed)
	if not _wc.weapon_changed.is_connected(_on_weapon_changed):
		_wc.weapon_changed.connect(_on_weapon_changed)
	if _equipment != null and not _equipment.equipment_changed.is_connected(_refresh_equipment):
		_equipment.equipment_changed.connect(_refresh_equipment)
	if not _player.health_changed.is_connected(_refresh_health):
		_player.health_changed.connect(_refresh_health)


func _close() -> void:
	_close_info_page()
	if _character_panel != null:
		_character_panel.close()
	if _mod_panel != null:
		_mod_panel.close()
	if _hotkey_menu != null:
		_hotkey_menu.hide()
	if _quick_menu != null:
		_quick_menu.hide()
	ItemUI.close_all()
	hide()
	UiState.remove(self)


func _open_character() -> void:
	if _character_panel != null:
		_character_panel.open()


# Esc：先关二级界面，再关 Tab 面板
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if _info_overlay != null and _info_overlay.visible:
		_close_info_page()
		get_viewport().set_input_as_handled()


func _build_slots() -> void:
	# 武器槽（4 个）：0/1 长枪，2 手枪，3 近战
	for child in _weapon_slots_row.get_children():
		_weapon_slots_row.remove_child(child)
		child.queue_free()
	_weapon_slots.clear()
	for i in range(4):
		var slot = WEAPON_SLOT_SCENE.instantiate()
		slot.slot_index = i
		slot.accepts_long = i in [0, 1]
		slot.accepts_pistol = i == 2
		slot.accepts_melee = i == 3
		slot.hotkey_editable = true
		_weapon_slots_row.add_child(slot)
		slot.context_requested.connect(_on_weapon_slot_context)
		slot.drop_received.connect(_on_weapon_slot_dropped)
		slot.hotkey_requested.connect(_on_hotkey_requested)
		_weapon_slots.append(slot)

	# 服装/护甲槽（按玩家装备栏布局生成）
	for child in _gear_slots_row.get_children():
		_gear_slots_row.remove_child(child)
		child.queue_free()
	_gear_views.clear()
	if _equipment == null or _equipment.layout == null:
		return
	for slot_data in _equipment.get_slots():
		var view = GEAR_SLOT_SCENE.instantiate()
		_gear_slots_row.add_child(view)
		view.setup(slot_data)
		view.context_requested.connect(_on_gear_slot_context)
		view.drop_received.connect(_on_gear_slot_dropped)
		_gear_views[slot_data.id] = view


func _refresh_all() -> void:
	_refresh_equipment()
	_refresh_list()
	_refresh_health()
	_refresh_tabs()


func _refresh_equipment() -> void:
	if _wc != null:
		for i in range(_weapon_slots.size()):
			var stack: ItemStack = null
			if i < _wc._slots.size():
				stack = _wc._slots[i]
			_weapon_slots[i].set_stack(stack)
			_weapon_slots[i].set_hotkey(_wc.get_slot_hotkey(i))

	if _equipment != null:
		for slot_id in _gear_views:
			var view: GearSlotView = _gear_views[slot_id]
			view.set_stack(_equipment.get_slot_stack(slot_id))
			view.set_blocked(_equipment.is_slot_blocked(slot_id))


func _refresh_list() -> void:
	if _player == null or _player.inventory == null:
		return
	_refresh_container_tabs()
	var inv: Inventory = _player.inventory
	_list.clear()
	for stack in _active_items():
		if stack == null or stack.item == null:
			continue
		var line := stack.get_display_name()
		if stack.count > 1:
			line += "  ×%d" % stack.count
		if _active_container == null and stack.item is WeaponData:
			line += "  [双击装备]"
		elif _active_container != null:
			line += "  [右键取出]"
		_list.add_item(line)

	if _active_container != null:
		var gear := _active_container.get_container_gear()
		_capacity_label.text = "容器 %.1f / %.1f    内容重量 %.2f kg" % [
			_active_container.get_contents_volume(),
			ItemContainerService.get_capacity(_active_container),
			_active_container.get_contents_weight(),
		]
	else:
		var weight_text := "负重 %.1f / %.1f" % [inv.get_total_weight(), inv.max_weight]
		if _player.has_method("get_carried_weight"):
			weight_text = "负重 %.1f / %.1f" % [_player.get_carried_weight(), _player.get_weight_capacity()]
			if _player.is_overweight():
				weight_text += "（超重）"
		_capacity_label.text = "容积 %.1f / %.1f    %s" % [
			inv.get_total_volume(),
			inv.max_volume,
			weight_text,
		]


# 当前列表对应背包，还是某件穿戴容器
func _active_items() -> Array[ItemStack]:
	if _active_container != null:
		return _active_container.contents
	if _player == null or _player.inventory == null:
		return []
	return _player.inventory.items


func _refresh_container_tabs() -> void:
	if _container_tabs == null:
		return
	if _active_container != null and not _worn_container_stacks().has(_active_container):
		_active_container = null
	for child in _container_tabs.get_children():
		child.queue_free()

	var bag_btn := Button.new()
	bag_btn.text = "背包"
	bag_btn.toggle_mode = true
	bag_btn.button_pressed = _active_container == null
	bag_btn.pressed.connect(_select_container.bind(null))
	_container_tabs.add_child(bag_btn)

	for stack in _worn_container_stacks():
		var btn := Button.new()
		btn.text = "%s %.1f/%.1f" % [
			stack.get_display_name(),
			stack.get_contents_volume(),
			ItemContainerService.get_capacity(stack),
		]
		btn.toggle_mode = true
		btn.button_pressed = stack == _active_container
		btn.pressed.connect(_select_container.bind(stack))
		_container_tabs.add_child(btn)


func _select_container(stack: ItemStack) -> void:
	# 容器被脱下/丢弃后自动回到背包视图
	if stack != null and not _worn_container_stacks().has(stack):
		stack = null
	_active_container = stack
	_refresh_list()


func _take_out_from_container(index: int) -> void:
	if _active_container == null or _player == null or _player.inventory == null:
		return
	var taken := ItemContainerService.take_at(_active_container, index)
	if taken == null:
		return
	if _player.inventory.add_stack(taken) != 0:
		# 背包放不下就放回去
		ItemContainerService.store(_active_container, taken.item, taken.count, taken.weapon_state)
		_status("背包放不下。")
		return
	_refresh_all()
	_status("已取出 %s。" % taken.item.display_name)


func _refresh_health(_current: float = 0.0, _maximum: float = 0.0) -> void:
	if _health_box == null or _player == null:
		return
	for child in _health_box.get_children():
		child.queue_free()
	var health: HealthComponent = _player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return
	var total := Label.new()
	total.text = "总体生命  %.0f / %.0f" % [health.current_health, health.max_health]
	total.add_theme_font_size_override("font_size", 13)
	_health_box.add_child(total)
	for part in health.get_parts_snapshot():
		var label := Label.new()
		var name := str(part.get("name", "部位"))
		if bool(part.get("blacked", false)):
			label.text = "%s  黑肢" % name
			label.modulate = Color(1.0, 0.4, 0.35)
		else:
			label.text = "%s  %.0f / %.0f" % [name, float(part.get("current", 0.0)), float(part.get("max", 0.0))]
		label.add_theme_font_size_override("font_size", 12)
		_health_box.add_child(label)


func _refresh_tabs() -> void:
	_refresh_skills()
	_refresh_mods()
	_refresh_log()
	if _skills_box != null:
		_skills_box.visible = _info_page == "skills"
	if _mods_box != null:
		_mods_box.visible = _info_page == "body"
	if _log_box != null:
		_log_box.visible = _info_page == "log"


func _refresh_skills() -> void:
	if _skills_box == null:
		return
	_clear_box(_skills_box)
	var ss = get_tree().get_first_node_in_group("skill_system")
	var data: Dictionary = {}
	if ss != null and typeof(ss.skills) == TYPE_DICTIONARY:
		data = ss.skills
	elif GameState.profile != null:
		data = GameState.profile.skills
	for id in data:
		var entry = data[id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var skill := ContentRegistry.get_skill(str(id))
		var name := skill.display_name if skill != null else str(id)
		var level := int(entry.get("level", 1))
		var exp := float(entry.get("exp", 0.0))
		var label := Label.new()
		label.text = "%s    等级 %d    经验 %.0f" % [name, level, exp]
		label.add_theme_font_size_override("font_size", 13)
		_skills_box.add_child(label)


func _refresh_mods() -> void:
	if _mods_box == null:
		return
	_clear_box(_mods_box)
	var body_title := Label.new()
	body_title.text = "身体改造"
	body_title.add_theme_font_size_override("font_size", 15)
	_mods_box.add_child(body_title)
	var any_body := false
	if GameState.profile != null:
		for id in GameState.profile.body_modifications:
			var mod := ContentRegistry.get_item(str(id)) as BodyModifierData
			if mod == null:
				continue
			any_body = true
			var label := Label.new()
			label.text = "• %s  —  %s" % [mod.display_name, mod.description]
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", 12)
			_mods_box.add_child(label)
	if not any_body:
		var none := Label.new()
		none.text = "（未安装身体改造）"
		none.modulate = Color(1, 1, 1, 0.45)
		_mods_box.add_child(none)

	_mods_box.add_child(HSeparator.new())
	var parts_title := Label.new()
	parts_title.text = "部位类型"
	parts_title.add_theme_font_size_override("font_size", 15)
	_mods_box.add_child(parts_title)
	var health: HealthComponent = null
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		health = player.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		for part in health.get_parts_snapshot():
			var label := Label.new()
			var part_name := str(part.get("name", "部位"))
			var mechanical := health.is_part_mechanical(int(part.get("part", -1)))
			label.text = "%s  ·  %s" % [part_name, "机械" if mechanical else "生物"]
			label.add_theme_font_size_override("font_size", 12)
			label.modulate = Color(0.7, 0.85, 1.0) if mechanical else Color(0.9, 0.9, 0.9)
			_mods_box.add_child(label)


func _refresh_log() -> void:
	if _log_box == null:
		return
	_clear_box(_log_box)
	for text in GameLog.entries:
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 12)
		_log_box.add_child(label)


func _clear_box(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _on_game_log_entry(_text: String) -> void:
	if visible:
		_refresh_log()


func _open_quick_bind(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is ConsumableData):
		return
	_quick_bind_index = index
	_quick_bind_slot = -1
	_quick_menu.clear()
	for i in range(10):
		var key := (i + 1) % 10
		var current := ""
		if GameState.profile != null and i < GameState.profile.quick_items.size():
			current = str(GameState.profile.quick_items[i])
		var suffix := "（当前）" if current == stack.item.id else ""
		_quick_menu.add_item("快捷键 %d%s" % [key, suffix], i)
		_quick_menu.set_item_metadata(i, i)
	_quick_menu.add_separator()
	_quick_menu.add_item("清除该物品的快捷绑定", 10)
	_quick_menu.set_item_metadata(10, -1)
	_quick_menu.popup(Rect2i(get_viewport().get_mouse_position(), Vector2i(220, 12 * 28)))


func _on_quick_bind_selected(id: int) -> void:
	if _quick_bind_index < 0 or GameState.profile == null:
		return
	var slot := int(_quick_menu.get_item_metadata(id))
	if slot < 0:
		var arr: Array[String] = []
		arr.assign(GameState.profile.quick_items)
		for i in range(arr.size()):
			if arr[i] == str(_player.inventory.items[_quick_bind_index].item.id):
				arr[i] = ""
		GameState.profile.quick_items = arr
	else:
		var arr: Array[String] = []
		arr.assign(GameState.profile.quick_items)
		while arr.size() < 10:
			arr.append("")
		arr[slot] = str(_player.inventory.items[_quick_bind_index].item.id)
		GameState.profile.quick_items = arr
	var quickbar = get_tree().get_first_node_in_group("quick_use_bar")
	if quickbar != null and quickbar.has_method("refresh"):
		quickbar.refresh()
	_status("快捷栏已更新。")


func _on_inventory_changed() -> void:
	if visible:
		_refresh_list()
		_refresh_tabs()


func _on_weapon_changed(_weapon_name: String) -> void:
	if visible:
		_refresh_equipment()


func _on_unequip_pressed() -> void:
	if _wc != null:
		_wc.unequip_current_to_backpack()
		_refresh_all()


func _on_backpack_list_item_activated(index: int) -> void:
	if _active_container != null:
		_take_out_from_container(index)
		return
	_equip_weapon_from_index(index)


# ==================== 右键菜单 ====================
func _on_list_item_clicked(index: int, _at_position: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_RIGHT:
		return
	var items := _active_items()
	if _player == null or index < 0 or index >= items.size():
		return
	var stack: ItemStack = items[index]
	if stack == null or stack.item == null:
		return

	if _active_container != null:
		ItemUI.open_context(stack, ["take_out", "view", "drop"], _on_context_action.bind("container", index))
		return

	var actions: Array = []
	if stack.item is WeaponData:
		var wd := stack.item as WeaponData
		if wd.is_melee():
			actions = ["equip", "rename", "view", "drop"]
		else:
			actions = ["equip", "unload", "reload", "change_ammo", "rename", "view", "drop"]
	elif stack.item is GearData:
		actions = ["equip", "view", "drop"]
		if stack.is_container():
			actions.insert(1, "open_container")
		elif _worn_container_stacks().size() > 0:
			actions.insert(1, "store_container")
	elif stack.item is ConsumableData:
		actions = ["use", "view", "drop"]
		if UiState.is_raid():
			actions.insert(1, "bind_quick")
	elif stack.item is BodyModifierData:
		var body_mod := stack.item as BodyModifierData
		if not body_mod.requires_medical_terminal and not GameState.profile.body_modifications.has(body_mod.id):
			actions = ["install_body", "view", "drop"]
		else:
			actions = ["view", "drop"]
	else:
		actions = ["view", "drop"]

	ItemUI.open_context(stack, actions, _on_context_action.bind("backpack", index))


func _on_weapon_slot_context(slot_index: int) -> void:
	if _wc == null or slot_index < 0 or slot_index >= _wc._slots.size():
		return
	var stack: ItemStack = _wc._slots[slot_index]
	if stack == null:
		return
	var wd := stack.item as WeaponData
	var actions: Array = ["unequip", "mod", "rename", "view", "drop"]
	if wd != null and not wd.is_melee():
		actions = ["unequip", "unload", "reload", "change_ammo", "mod", "rename", "view", "drop"]
	ItemUI.open_context(stack, actions, _on_context_action.bind("weapon", slot_index))


func _on_hotkey_requested(slot_index: int) -> void:
	_hotkey_slot = slot_index
	_hotkey_menu.clear()
	for i in range(10):
		var key := (i + 1) % 10
		_hotkey_menu.add_item("快捷键 %d" % key, i)
		_hotkey_menu.set_item_metadata(i, key)
	_hotkey_menu.add_separator()
	_hotkey_menu.add_item("清除快捷键", 10)
	_hotkey_menu.set_item_metadata(10, -1)
	_hotkey_menu.popup(Rect2i(get_viewport().get_mouse_position(), Vector2i(160, 12 * 28)))


func _on_hotkey_selected(id: int) -> void:
	if _hotkey_slot < 0 or _wc == null:
		return
	var key := int(_hotkey_menu.get_item_metadata(id))
	_wc.set_slot_hotkey(_hotkey_slot, key)
	_refresh_equipment()
	_status("快捷键已设置：%s" % ("未绑定" if key < 0 else str(key)))


func _on_hotkeys_changed() -> void:
	_refresh_equipment()


func _on_gear_slot_context(slot_id: String) -> void:
	if _equipment == null:
		return
	var stack := _equipment.get_slot_stack(slot_id)
	if stack == null:
		return
	var gear_actions: Array = ["unequip", "view", "drop"]
	if stack.is_container():
		gear_actions.insert(1, "open_container")
	ItemUI.open_context(stack, gear_actions, _on_context_action.bind("gear:" + slot_id, -1))


func _on_context_action(action: String, _stack: ItemStack, source: String, index: int) -> void:
	match action:
		"equip":
			if source == "backpack":
				_equip_from_backpack_index(index)
		"unequip":
			if source == "weapon":
				_wc.unequip_slot_to_backpack(index)
				_refresh_all()
			elif source.begins_with("gear:"):
				_unequip_gear(source.substr(5))
		"use":
			if source == "backpack":
				_use_consumable(index)
		"bind_quick":
			if source == "backpack":
				_open_quick_bind(index)
		"open_container":
			if source == "backpack":
				_open_gear_container_from_backpack(index)
			elif source.begins_with("gear:"):
				_open_gear_container(source.substr(5))
		"store_container":
			if source == "backpack":
				_open_store_picker(index)
		"take_out":
			if source == "container":
				_take_out_from_container(index)
		"install_body":
			if source == "backpack":
				_install_body_mod(index)
		"rename_done":
			_refresh_all()
		"unload":
			if source == "backpack":
				_unload_backpack_weapon(index)
			elif source == "weapon":
				_unload_weapon_slot(index)
		"reload":
			if source == "backpack":
				_reload_backpack_weapon(index)
			elif source == "weapon":
				_reload_weapon_slot(index)
		"change_ammo":
			_context_change_ammo(source, index)
		"mod":
			if source == "weapon" and _mod_panel != null:
				_mod_panel.open(index)
		"drop":
			_drop_item(source, index)


# ==================== 弹种 ====================
func _context_change_ammo(source: String, index: int) -> void:
	var stack: ItemStack = null
	if source == "backpack" and _player != null and index >= 0 and index < _player.inventory.items.size():
		stack = _player.inventory.items[index]
	elif source == "weapon" and _wc != null and index >= 0 and index < _wc._slots.size():
		stack = _wc._slots[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if wd.is_melee():
		return
	var ids: Array[String] = []
	for id in ContentRegistry.get_ammo_ids_for_caliber(wd.caliber):
		if _inventory_count(id) > 0 or (stack.weapon_state != null and stack.weapon_state.loaded_ammo_id == id):
			ids.append(id)
	ItemUI.open_ammo_picker(stack, ids, _apply_ammo_choice.bind(stack))


func _inventory_count(item_id: String) -> int:
	if _player == null or _player.inventory == null:
		return 0
	var total := 0
	for stack in _player.inventory.items:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	return total


func _apply_ammo_choice(ammo_id: String, stack: ItemStack) -> void:
	if stack == null:
		return
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if _wc != null and _wc.get_current_weapon_state() == stack.weapon_state:
		_wc.change_ammo_type(ammo_id)
	else:
		_swap_backpack_ammo(stack, ammo_id)
	_refresh_all()


func _swap_backpack_ammo(stack: ItemStack, ammo_id: String) -> void:
	if _player == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo == null or ammo.caliber != wd.caliber:
		return
	if ws.loaded_ammo_id == ammo_id and ws.magazine_ammo > 0:
		ws.preferred_ammo_id = ammo_id
		return
	var available := _inventory_count(ammo_id)
	if available <= 0:
		_status("没有 %s 备弹。" % ammo.display_name)
		return
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var load_count := mini(available, capacity)
	var old_id := ws.loaded_ammo_id
	var old_count := ws.magazine_ammo
	if old_count > 0 and old_id != "":
		var old_ammo := ContentRegistry.get_item(old_id) as AmmoData
		if old_ammo == null or not _player.inventory.can_add(old_ammo, old_count):
			_status("背包空间不足，无法退出原弹匣。")
			return
		_player.inventory.add(old_ammo, old_count)
	_consume_inventory_ammo(ammo_id, load_count)
	ws.magazine_ammo = load_count
	ws.loaded_ammo_id = ammo_id
	ws.preferred_ammo_id = ammo_id
	_player.inventory.inventory_changed.emit()
	_status("已换弹种：%s ×%d。" % [ammo.display_name, load_count])


# ==================== 弹匣：退出 / 装填 ====================
func _weapon_ammo_id(wd: WeaponData, ws: WeaponState = null) -> String:
	if ws != null and ws.preferred_ammo_id != "":
		return ws.preferred_ammo_id
	return ContentRegistry.find_ammo_id_for_caliber(wd.caliber)


func _ensure_weapon_state(stack: ItemStack) -> WeaponState:
	var wd := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if wd != null and stack.weapon_state.magazine_ammo > 0 and stack.weapon_state.loaded_ammo_id == "":
		stack.weapon_state.loaded_ammo_id = _weapon_ammo_id(wd)
	if wd != null and stack.weapon_state.preferred_ammo_id == "":
		stack.weapon_state.preferred_ammo_id = stack.weapon_state.loaded_ammo_id
		if stack.weapon_state.preferred_ammo_id == "":
			stack.weapon_state.preferred_ammo_id = _weapon_ammo_id(wd)
	return stack.weapon_state


func _unload_backpack_weapon(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	if ws.magazine_ammo <= 0:
		_status("%s 的弹匣是空的。" % wd.display_name)
		return
	var ammo_id := ws.loaded_ammo_id if ws.loaded_ammo_id != "" else _weapon_ammo_id(wd)
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null or ammo.item_type != ItemData.ItemType.AMMO:
		_status("找不到 %s 对应的弹药。" % wd.display_name)
		return
	var count := ws.magazine_ammo
	if not _player.inventory.can_add(ammo, count):
		_status("背包空间不足，无法退出弹匣。")
		return
	_player.inventory.add(ammo, count)
	ws.magazine_ammo = 0
	ws.loaded_ammo_id = ""
	_player.inventory.inventory_changed.emit()
	if _wc != null and _wc._current_state == ws:
		_wc.ammo_changed.emit(0, _wc.get_current_max_ammo())
	_refresh_all()
	_status("已从 %s 退出 %d 发。" % [wd.display_name, count])


func _reload_backpack_weapon(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		_status("%s 弹匣已满。" % wd.display_name)
		return
	var ammo_id := _weapon_ammo_id(wd, ws)
	var consumed := _consume_inventory_ammo(ammo_id, needed)
	if consumed <= 0:
		_status("没有可用的 %s 弹药。" % wd.display_name)
		return
	ws.magazine_ammo += consumed
	ws.loaded_ammo_id = ammo_id
	_player.inventory.inventory_changed.emit()
	if _wc != null and _wc._current_state == ws:
		_wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	_refresh_all()
	_status("已为 %s 装填 %d 发。" % [wd.display_name, consumed])


func _unload_weapon_slot(slot_index: int) -> void:
	if _wc == null or slot_index < 0 or slot_index >= _wc._slots.size():
		return
	var stack: ItemStack = _wc._slots[slot_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	if ws.magazine_ammo <= 0:
		_status("%s 的弹匣是空的。" % wd.display_name)
		return
	var ammo_id := ws.loaded_ammo_id if ws.loaded_ammo_id != "" else _weapon_ammo_id(wd)
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null or ammo.item_type != ItemData.ItemType.AMMO:
		_status("找不到 %s 对应的弹药。" % wd.display_name)
		return
	var count := ws.magazine_ammo
	if _player == null or not _player.inventory.can_add(ammo, count):
		_status("背包空间不足，无法退出弹匣。")
		return
	_player.inventory.add(ammo, count)
	ws.magazine_ammo = 0
	ws.loaded_ammo_id = ""
	_player.inventory.inventory_changed.emit()
	if _wc._current_state == ws:
		_wc.ammo_changed.emit(0, _wc.get_current_max_ammo())
	_refresh_all()
	_status("已从 %s 退出 %d 发。" % [wd.display_name, count])


func _reload_weapon_slot(slot_index: int) -> void:
	if _wc == null or slot_index < 0 or slot_index >= _wc._slots.size():
		return
	var stack: ItemStack = _wc._slots[slot_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		_status("%s 弹匣已满。" % wd.display_name)
		return
	var ammo_id := _weapon_ammo_id(wd, ws)
	var consumed := _consume_inventory_ammo(ammo_id, needed)
	if consumed <= 0:
		_status("没有可用的 %s 弹药。" % wd.display_name)
		return
	ws.magazine_ammo += consumed
	ws.loaded_ammo_id = ammo_id
	_player.inventory.inventory_changed.emit()
	if _wc._current_state == ws:
		_wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	_refresh_all()
	_status("已为 %s 装填 %d 发。" % [wd.display_name, consumed])


func _consume_inventory_ammo(ammo_id: String, amount: int) -> int:
	if _player == null or ammo_id == "" or amount <= 0:
		return 0
	var remaining := amount
	var i := 0
	while i < _player.inventory.items.size() and remaining > 0:
		var s: ItemStack = _player.inventory.items[i]
		if s != null and s.item != null and s.item.id == ammo_id and s.count > 0:
			var take := mini(remaining, s.count)
			s.count -= take
			remaining -= take
			if s.count <= 0:
				_player.inventory.items.remove_at(i)
				continue
		i += 1
	return amount - remaining


# 拖拽弹药到背包列表中的武器行
func can_reload_backpack_at(index: int, data: Variant) -> bool:
	if _player == null or typeof(data) != TYPE_DICTIONARY:
		return false
	if str(data.get("source", "")) != "backpack":
		return false
	if index < 0 or index >= _player.inventory.items.size():
		return false
	var weapon_stack: ItemStack = _player.inventory.items[index]
	if weapon_stack == null or not (weapon_stack.item is WeaponData):
		return false
	var ammo_stack = data.get("stack")
	if not (ammo_stack is ItemStack) or ammo_stack.item == null:
		return false
	if ammo_stack.item.item_type != ItemData.ItemType.AMMO:
		return false
	var wd := weapon_stack.item as WeaponData
	if ammo_stack.item.caliber != wd.caliber:
		return false
	var ws := _ensure_weapon_state(weapon_stack)
	return AttachmentService.get_effective_mag_capacity(wd, ws) > ws.magazine_ammo


func reload_backpack_at(index: int, data: Dictionary) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var weapon_stack: ItemStack = _player.inventory.items[index]
	var ammo_source := str(data.get("source", ""))
	var ammo_index := int(data.get("index", -1))
	var ammo_stack: ItemStack = data.get("stack")
	if ammo_stack == null or ammo_source != "backpack":
		return
	if ammo_index < 0 or ammo_index >= _player.inventory.items.size():
		return
	if _player.inventory.items[ammo_index] != ammo_stack:
		return
	var wd := weapon_stack.item as WeaponData
	var ws := _ensure_weapon_state(weapon_stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	var take := mini(needed, ammo_stack.count)
	if take <= 0:
		return
	ammo_stack.count -= take
	if ammo_stack.count <= 0:
		_player.inventory.items.remove_at(ammo_index)
	ws.magazine_ammo += take
	ws.loaded_ammo_id = ammo_stack.item.id
	ws.preferred_ammo_id = ammo_stack.item.id
	_player.inventory.inventory_changed.emit()
	if _wc != null and _wc._current_state == ws:
		_wc.ammo_changed.emit(ws.magazine_ammo, capacity)
	_refresh_all()
	_status("已为 %s 装填 %d 发。" % [wd.display_name, take])


# ==================== 拖拽 ====================
func make_backpack_drag_data(index: int) -> Dictionary:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return {}
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or stack.item == null:
		return {}
	return {"source": "backpack", "index": index, "stack": stack}


func can_drop_on_backpack(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var source := str(data.get("source", ""))
	return source.begins_with("slot") or source == "gear"


func drop_on_backpack(data: Variant) -> void:
	var source := str(data.get("source", ""))
	if source.begins_with("slot"):
		_wc.unequip_slot_to_backpack(int(source.substr(4)))
		_refresh_all()
	elif source == "gear":
		_unequip_gear(str(data.get("slot_id", "")))


func _on_weapon_slot_dropped(slot_index: int, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))
	if source == "backpack":
		_equip_weapon_at_slot(index, slot_index)
	elif source.begins_with("slot"):
		var from_slot := int(source.substr(4))
		if from_slot != slot_index:
			_swap_weapon_slots(from_slot, slot_index)


func _on_gear_slot_dropped(slot_id: String, data: Dictionary) -> void:
	if _equipment == null or _player == null:
		return
	if str(data.get("source", "")) != "backpack":
		return
	var index := int(data.get("index", -1))
	if index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or stack.item == null:
		return
	if _equipment.layout == null:
		return
	var slot := _equipment.layout.find_slot(slot_id)
	if slot == null or not slot.accepts(stack.item):
		_status("这个物品不能放进该装备槽。")
		return
	if not _equipment.can_accept(slot_id, stack):
		_status("该部位已被身体装备覆盖，不能穿装备。")
		return
	_player.inventory.items.remove_at(index)
	_player.inventory.inventory_changed.emit()
	var old := _equipment.equip(slot_id, stack)
	_refresh_all()
	_status("已装备 %s。" % stack.item.display_name)
	if old != null and _player.inventory.add(old.item, old.count, old.weapon_state) != 0:
		_status("换下的装备无法放回背包，已丢失。")


func _on_drag_catcher_dropped(data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))
	if source == "backpack":
		_drop_item("backpack", index)
	elif source.begins_with("slot"):
		_drop_item("weapon", int(source.substr(4)))
	elif source == "gear":
		_drop_item("gear:" + str(data.get("slot_id", "")), -1)


func _equip_weapon_at_slot(index: int, slot_index: int) -> void:
	if _player == null or _wc == null:
		return
	if index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if slot_index in [0, 1] and wd.weapon_class != WeaponData.WeaponClass.LONG:
		_status("这个槽位只能放长枪。")
		return
	if slot_index == 2 and not wd.is_pistol():
		_status("这个槽位只能放带手枪标签的武器。")
		return
	if slot_index == 3 and not wd.is_melee():
		_status("这个槽位只能放近战武器。")
		return
	if _wc._slots[slot_index] != null:
		_status("目标武器槽已被占用。")
		return
	_ensure_weapon_state_full(stack)
	_player.inventory.items.remove_at(index)
	_player.inventory.inventory_changed.emit()
	_wc._slots[slot_index] = stack
	_wc._switch_to(slot_index)
	_refresh_all()


func _ensure_weapon_state_full(stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData) or stack.weapon_state != null:
		return
	var wd := stack.item as WeaponData
	stack.weapon_state = WeaponState.new()
	stack.weapon_state.magazine_ammo = wd.max_ammo
	stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	stack.weapon_state.current_durability = wd.max_durability


func _swap_weapon_slots(from_slot: int, to_slot: int) -> void:
	if _wc == null or from_slot == to_slot:
		return
	# 手里拿着的槽位不参与交换，避免 HUD/当前武器状态错位
	if _wc._current_index == from_slot or _wc._current_index == to_slot:
		return
	var from_stack: ItemStack = _wc._slots[from_slot]
	var to_stack: ItemStack = _wc._slots[to_slot]
	if from_stack == null or not (from_stack.item is WeaponData):
		return
	if to_stack == null:
		return
	if to_slot in [0, 1] and (from_stack.item as WeaponData).weapon_class != WeaponData.WeaponClass.LONG:
		return
	if to_slot == 2 and not (from_stack.item as WeaponData).is_pistol():
		return
	if to_slot == 3 and not (from_stack.item as WeaponData).is_melee():
		return
	_wc._slots[from_slot] = to_stack
	_wc._slots[to_slot] = from_stack
	_refresh_all()


func _equip_from_backpack_index(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or stack.item == null:
		return
	if stack.item is WeaponData:
		_equip_weapon_from_index(index)
	elif stack.item is GearData:
		if _equipment == null:
			return
		var slot_id := _equipment.find_empty_slot_for(stack.item)
		if slot_id == "":
			_status("没有空装备槽。")
			return
		_player.inventory.items.remove_at(index)
		_player.inventory.inventory_changed.emit()
		_equipment.equip(slot_id, stack)
		_refresh_all()
		_status("已装备 %s。" % stack.item.display_name)


func _equip_weapon_from_index(index: int) -> void:
	if _player == null or _wc == null:
		return
	var inv: Inventory = _player.inventory
	if index < 0 or index >= inv.items.size():
		return
	var stack: ItemStack = inv.items[index]
	if not (stack.item is WeaponData):
		return
	if _wc.equip_from_backpack(stack):
		inv.items.remove_at(index)
		inv.inventory_changed.emit()
		_refresh_all()


func _unequip_gear(slot_id: String) -> void:
	if _equipment == null:
		return
	var stack := _equipment.get_slot_stack(slot_id)
	if stack == null:
		return
	if _player.inventory.add_stack(stack) != 0:
		_status("背包放不下，装备仍在身上。")
		return
	_equipment.unequip(slot_id)
	_refresh_all()


func _use_consumable(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is ConsumableData):
		return
	var consumable := stack.item as ConsumableData
	var health: HealthComponent = _player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return
	var status: DamageController = _player.get_node_or_null("DamageController") as DamageController
	var can_cure := status != null and (
		(consumable.cure_bleed and status.has_effect("bleed")) or
		(consumable.cure_burn and status.has_effect("burn")) or
		(consumable.cure_poison and status.has_effect("poison")) or
		(consumable.cure_emp and status.has_effect("emp"))
	)
	if health.current_health >= health.max_health and health.has_blacked_part() == false and not can_cure:
		_status("生命已满，不需要使用。")
		return

	var restored := 0
	if consumable.restore_blacked_parts > 0:
		if not health.has_blacked_part():
			_status("没有黑肢，不需要手术。")
			return
		for i in range(consumable.restore_blacked_parts):
			if health.restore_blacked_part(consumable.surgery_restore_ratio):
				restored += 1
		if restored <= 0:
			_status("没有可手术的黑肢。")
			return

	health.heal(consumable.heal_amount)
	var cured: Array[String] = []
	if status != null:
		if consumable.cure_bleed:
			status.clear_effect("bleed")
			cured.append("流血")
		if consumable.cure_burn:
			status.clear_effect("burn")
			cured.append("燃烧")
		if consumable.cure_poison:
			status.clear_effect("poison")
			cured.append("中毒")
		if consumable.cure_emp:
			status.clear_effect("emp")
			cured.append("EMP")
	EventBus.skill_exp_gained.emit("medical", 20.0)
	stack.count -= 1
	if stack.count <= 0:
		_player.inventory.items.remove_at(index)
	_player.inventory.inventory_changed.emit()
	_refresh_all()
	if restored > 0:
		_status("使用 %s，修复 %d 个黑肢。" % [consumable.display_name, restored])
	elif not cured.is_empty():
		_status("使用 %s，解除%s。" % [consumable.display_name, "、".join(cured)])
	else:
		_status("使用 %s，恢复 %.0f 生命。" % [consumable.display_name, consumable.heal_amount])


func _install_body_mod(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not (stack.item is BodyModifierData):
		return
	var mod := stack.item as BodyModifierData
	if mod.requires_medical_terminal:
		_status("该改造需要基地医疗终端，战局内不能安装。")
		return
	var skill_system = get_tree().get_first_node_in_group("skill_system")
	var level := 1
	if skill_system != null and skill_system.has_method("get_skill_level"):
		level = int(skill_system.get_skill_level(mod.required_skill_id))
	if level < mod.required_skill_level:
		_status("医疗技能不足，需要 %d 级。" % mod.required_skill_level)
		return
	if GameState.profile.body_modifications.has(mod.id):
		_status("该改造已经安装。")
		return
	for ing in mod.required_items:
		if ing != null and ing.item_id != "" and _count_inventory(ing.item_id) < ing.count:
			_status("缺少安装材料：%s。" % ing.item_id)
			return

	_player.inventory.remove_item(mod.id, 1)
	for ing in mod.required_items:
		if ing != null and ing.item_id != "":
			_player.inventory.remove_item(ing.item_id, ing.count)
	GameState.profile.body_modifications.append(mod.id)
	_player.refresh_body_modifications()
	_refresh_all()
	_status("已安装 %s（战地手术）。" % mod.display_name)


func _count_inventory(item_id: String) -> int:
	var total := 0
	for stack in _player.inventory.items:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	return total


func _drop_item(source: String, index: int) -> void:
	var stack: ItemStack = null
	if source == "backpack":
		if index < 0 or index >= _player.inventory.items.size():
			return
		stack = _player.inventory.items[index]
		_player.inventory.items.remove_at(index)
	elif source == "container":
		if _active_container == null:
			return
		stack = ItemContainerService.take_at(_active_container, index)
		if stack == null:
			return
	elif source == "weapon":
		stack = _wc.take_slot(index)
	elif source.begins_with("gear:"):
		if _equipment != null:
			stack = _equipment.unequip(source.substr(5))

	if stack == null or stack.item == null:
		return
	_player.inventory.inventory_changed.emit()
	_spawn_dropped(stack)
	_refresh_all()
	_status("已丢弃 %s（灰盒占位）。" % stack.item.display_name)


func _spawn_dropped(stack: ItemStack) -> void:
	if _player == null:
		return
	var pickup = PICKUP_SCENE.instantiate()
	get_tree().current_scene.add_child(pickup)

	var forward: Vector3 = -_player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	pickup.global_position = _player.global_position + forward * 0.9 + Vector3.UP * 0.45
	pickup.setup(stack)


func _status(text: String) -> void:
	_capacity_label.text = text

# ==================== 穿戴容器 ====================
func _worn_container_stacks() -> Array:
	var out: Array = []
	if _equipment == null:
		return out
	for slot in _equipment.get_slots():
		var stack := _equipment.get_slot_stack(slot.id)
		if stack != null and stack.is_container():
			out.append(stack)
	return out


func _open_gear_container(slot_id: String) -> void:
	if _equipment == null:
		return
	var stack := _equipment.get_slot_stack(slot_id)
	if stack == null or not stack.is_container():
		_status("这件装备没有储物空间。")
		return
	_open_container_stack(stack)


func _open_gear_container_from_backpack(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or not stack.is_container():
		return
	_open_container_stack(stack)


func _open_container_stack(stack: ItemStack) -> void:
	if _container_proxy == null:
		_container_proxy = GearContainerProxy.new()
		add_child(_container_proxy)
	_container_proxy.setup(stack)
	var loot = get_tree().get_first_node_in_group("loot_window")
	if loot != null and loot.has_method("open_loot"):
		loot.open_loot(_container_proxy)


func _open_store_picker(index: int) -> void:
	if _player == null or index < 0 or index >= _player.inventory.items.size():
		return
	var stack: ItemStack = _player.inventory.items[index]
	if stack == null or stack.item == null:
		return
	var containers := _worn_container_stacks()
	var usable: Array = []
	for c in containers:
		if ItemContainerService.can_store(c, stack.item, stack.count):
			usable.append(c)
	if usable.is_empty():
		_status("没有能放下它的容器（容积不足或类型不允许）。")
		return
	if _container_picker == null:
		_container_picker = PopupMenu.new()
		_container_picker.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_container_picker)
		_container_picker.id_pressed.connect(_on_store_container_selected)
	_container_picker.clear()
	_store_targets = usable
	for i in range(usable.size()):
		var c: ItemStack = usable[i]
		_container_picker.add_item("%s  %s" % [c.get_display_name(), ItemContainerService.describe(c)], i)
	_container_picker.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(240, 12 * 28)))
	_store_item_index = index


func _on_store_container_selected(id: int) -> void:
	if _store_item_index < 0 or _store_item_index >= _player.inventory.items.size():
		return
	if id < 0 or id >= _store_targets.size():
		return
	var target: ItemStack = _store_targets[id]
	var stack: ItemStack = _player.inventory.items[_store_item_index]
	if stack == null or stack.item == null:
		return
	if ItemContainerService.store(target, stack.item, stack.count, stack.weapon_state) == 0:
		_player.inventory.items.remove_at(_store_item_index)
		_player.inventory.inventory_changed.emit()
		_refresh_all()
		_status("已放进 %s。" % target.get_display_name())
	else:
		_status("放不进去，检查容积和类型限制。")