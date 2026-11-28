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
@warning_ignore("unused_private_class_variable")  # 由 InventoryMenuActions 访问
var _hotkey_slot: int = -1
var _character_panel: CharacterPanel = null
var _task_panel: TaskPanel = null
var _health_box: VBoxContainer = null
var _skills_box: VBoxContainer = null
var _mods_box: VBoxContainer = null
var _log_box: VBoxContainer = null
var _info_overlay: Control = null
@warning_ignore("unused_private_class_variable")  # 由 InventoryInfoOverlay 访问
var _info_title: Label = null
@warning_ignore("unused_private_class_variable")  # 由 InventoryInfoOverlay 访问
var _info_host: VBoxContainer = null
var _info_page: String = ""
var _quick_menu: PopupMenu = null
@warning_ignore("unused_private_class_variable")  # 由 InventoryMenuActions 访问
var _quick_bind_index: int = -1
var _active_container: ItemStack = null
var _container_tabs: HBoxContainer = null
var _container_proxy: GearContainerProxy = null
var _container_picker: PopupMenu = null
var _store_targets: Array = []
var _store_item_index: int = -1
var _filter_bar: ItemFilterBar = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("inventory_panel")
	hide()
	_btn_unequip.pressed.connect(_on_unequip_pressed)
	_btn_close.pressed.connect(_close)
	_list.item_clicked.connect(_on_list_item_clicked)
	_list.fixed_icon_size = Vector2i(18, 18)
	_character_panel = CharacterPanel.new()
	add_child(_character_panel)
	_task_panel = TaskPanel.new()
	add_child(_task_panel)
	_task_panel.data_changed.connect(_on_task_data_changed)
	_redesign_layout()
	_build_filter_bar()
	if not Settings.inventory_view_changed.is_connected(_on_inventory_view_changed):
		Settings.inventory_view_changed.connect(_on_inventory_view_changed)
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
		hint.text = "Tab 关闭 · 左侧装备/健康 · 右侧背包 · 顶部技能/改造/日志 · 悬停物品按 1~0 绑定快捷栏"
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
	_health_box.add_theme_constant_override("separation", 6)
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
	for entry in [["技能", "skills"], ["改造情况", "body"], ["日志", "log"], ["任务", "tasks"]]:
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
	InventoryInfoOverlay.build(self)


func _make_page(title: String) -> VBoxContainer:
	return InventoryInfoOverlay.make_page(self, title)


func _open_info_page(page: String) -> void:
	if page == "tasks":
		if _task_panel != null:
			_task_panel.open()
		return
	InventoryInfoOverlay.open(self, page)


func _on_task_data_changed() -> void:
	_refresh_all()


func _close_info_page() -> void:
	InventoryInfoOverlay.close(self)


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


func get_hovered_item_index() -> int:
	if _list == null or not _list.is_visible_in_tree():
		return -1
	var row := _list.get_item_at_position(_list.get_local_mouse_position())
	if row < 0:
		return -1
	return row_to_item_index(row)


func get_active_items() -> Array[ItemStack]:
	return _active_items()


func show_status(text: String) -> void:
	_status(text)


func _try_quick_bind(event: InputEvent) -> bool:
	var slot := InventoryQuickBind.slot_for_event(event)
	if slot < 0:
		return false
	return InventoryQuickBind.bind_hovered(self, slot) != ""


func _close() -> void:
	_close_info_page()
	if _character_panel != null:
		_character_panel.close()
	if _task_panel != null:
		_task_panel.close()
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
	if _try_quick_bind(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if _info_overlay != null and _info_overlay.visible:
		_close_info_page()
		get_viewport().set_input_as_handled()


func _build_slots() -> void:
	InventoryEquipmentTab.build_slots(self)


# 分类 / 排序条：放在背包标题和列表之间
func _build_filter_bar() -> void:
	var scroll := _list.get_parent()
	var box := scroll.get_parent()
	_filter_bar = ItemFilterBar.new()
	box.add_child(_filter_bar)
	box.move_child(_filter_bar, scroll.get_index())


func _on_inventory_view_changed(_category: String, _sort_mode: String) -> void:
	if visible:
		_refresh_list()


# ItemList 行号 → _active_items() 里的真实下标（分类/排序后两者不同）
func row_to_item_index(row: int) -> int:
	if _list == null or row < 0 or row >= _list.item_count:
		return -1
	var meta = _list.get_item_metadata(row)
	if meta == null:
		return row
	return int(meta)


func _refresh_all() -> void:
	_refresh_equipment()
	_refresh_list()
	_refresh_health()
	_refresh_tabs()


func _refresh_equipment() -> void:
	InventoryEquipmentTab.refresh(self)


func _refresh_list() -> void:
	GameState.prune_invalid_stacks()
	InventoryContainerTab.refresh_list(self)


# 当前列表对应背包，还是某件穿戴容器
func _active_items() -> Array[ItemStack]:
	return InventoryContainerTab.active_items(self)


func _refresh_container_tabs() -> void:
	InventoryContainerTab.refresh_tabs(self)


func _select_container(stack: ItemStack) -> void:
	InventoryContainerTab.select_container(self, stack)


func _take_out_from_container(index: int) -> void:
	InventoryContainerTab.take_out(self, index)


func _refresh_health(_current: float = 0.0, _maximum: float = 0.0) -> void:
	InventoryInfoTabs.refresh_health(_health_box, _player)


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
	InventoryInfoTabs.refresh_skills(_skills_box, get_tree())


func _refresh_mods() -> void:
	InventoryInfoTabs.refresh_mods(_mods_box, _player)


func _refresh_log() -> void:
	InventoryInfoTabs.refresh_log(_log_box)


func _clear_box(box: VBoxContainer) -> void:
	InventoryInfoTabs.clear(box)


func _on_game_log_entry(_text: String) -> void:
	if visible:
		_refresh_log()


func _open_quick_bind(index: int) -> void:
	InventoryMenuActions.open_quick_bind(self, index)


func _on_quick_bind_selected(id: int) -> void:
	InventoryMenuActions.on_quick_bind_selected(self, id)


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
	var item_index := row_to_item_index(index)
	if item_index < 0:
		return
	if _active_container != null:
		_take_out_from_container(item_index)
		return
	_equip_weapon_from_index(item_index)


# ==================== 右键菜单 ====================
func _on_list_item_clicked(index: int, _at_position: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_RIGHT:
		return
	var item_index := row_to_item_index(index)
	var items := _active_items()
	if _player == null or item_index < 0 or item_index >= items.size():
		return
	var stack: ItemStack = items[item_index]
	if stack == null or stack.item == null:
		return

	if _active_container != null:
		ItemUI.open_context(stack, ["take_out", "view", "drop"], _on_context_action.bind("container", item_index))
		return

	var actions: Array = []
	if stack.item is ToolData:
		var tool := stack.item as ToolData
		actions = ["view", "drop"]
		if tool.usable_as_weapon and UiState.is_raid():
			actions.insert(0, "equip")
	elif stack.item is WeaponData:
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
	elif stack.item is ThrowableData:
		actions = ["view", "drop"]
		if UiState.is_raid():
			actions.insert(0, "bind_quick")
	elif stack.item is BodyModifierData:
		var body_mod := stack.item as BodyModifierData
		if not body_mod.requires_medical_terminal and not GameState.profile.body_modifications.has(body_mod.id):
			actions = ["install_body", "view", "drop"]
		else:
			actions = ["view", "drop"]
	else:
		actions = ["view", "drop"]

	ItemUI.open_context(stack, actions, _on_context_action.bind("backpack", item_index))


func _on_weapon_slot_context(slot_index: int) -> void:
	InventoryMenuActions.on_weapon_slot_context(self, slot_index)


func _on_hotkey_requested(slot_index: int) -> void:
	InventoryMenuActions.on_hotkey_requested(self, slot_index)


func _on_hotkey_selected(id: int) -> void:
	InventoryMenuActions.on_hotkey_selected(self, id)


func _on_hotkeys_changed() -> void:
	_refresh_equipment()


func _on_gear_slot_context(slot_id: String) -> void:
	InventoryMenuActions.on_gear_slot_context(self, slot_id)


func _on_context_action(action: String, _stack: ItemStack, source: String, index: int) -> void:
	InventoryMenuActions.on_context_action(self, action, _stack, source, index)


# ==================== 弹种 ====================
func _context_change_ammo(source: String, index: int) -> void:
	InventoryMenuActions.context_change_ammo(self, source, index)


func _inventory_count(item_id: String) -> int:
	return InventoryAmmoActions.inventory_count(self, item_id)


func _apply_ammo_choice(ammo_id: String, stack: ItemStack) -> void:
	InventoryAmmoActions.apply_ammo_choice(self, ammo_id, stack)


func _swap_backpack_ammo(stack: ItemStack, ammo_id: String) -> void:
	InventoryAmmoActions.swap_backpack_ammo(self, stack, ammo_id)


# ==================== 弹匣：退出 / 装填 ====================
func _weapon_ammo_id(wd: WeaponData, ws: WeaponState = null) -> String:
	return InventoryAmmoActions.weapon_ammo_id(wd, ws)


func _ensure_weapon_state(stack: ItemStack) -> WeaponState:
	return InventoryAmmoActions.ensure_weapon_state(self, stack)


func _unload_backpack_weapon(index: int) -> void:
	InventoryAmmoActions.unload_backpack_weapon(self, index)


func _reload_backpack_weapon(index: int) -> void:
	InventoryAmmoActions.reload_backpack_weapon(self, index)


func _unload_weapon_slot(slot_index: int) -> void:
	InventoryAmmoActions.unload_weapon_slot(self, slot_index)


func _reload_weapon_slot(slot_index: int) -> void:
	InventoryAmmoActions.reload_weapon_slot(self, slot_index)


func _consume_inventory_ammo(ammo_id: String, amount: int) -> int:
	return InventoryAmmoActions.consume_inventory_ammo(self, ammo_id, amount)


# 拖拽弹药到背包列表中的武器行
func can_reload_backpack_at(index: int, data: Variant) -> bool:
	return InventoryAmmoActions.can_reload_backpack_at(self, index, data)


func reload_backpack_at(index: int, data: Dictionary) -> void:
	InventoryAmmoActions.reload_backpack_at(self, index, data)


# ==================== 拖拽 ====================
func make_backpack_drag_data(index: int) -> Dictionary:
	if _active_container != null:
		return {}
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
	InventoryEquipActions.drop_on_backpack(self, data)


func _on_weapon_slot_dropped(slot_index: int, data: Dictionary) -> void:
	InventoryEquipActions.on_weapon_slot_dropped(self, slot_index, data)


func _on_gear_slot_dropped(slot_id: String, data: Dictionary) -> void:
	InventoryEquipActions.on_gear_slot_dropped(self, slot_id, data)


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
	InventoryEquipActions.weapon_at_slot(self, index, slot_index)


func _ensure_weapon_state_full(stack: ItemStack) -> void:
	InventoryEquipActions.ensure_weapon_state_full(self, stack)


func _swap_weapon_slots(from_slot: int, to_slot: int) -> void:
	InventoryEquipActions.swap_weapon_slots(self, from_slot, to_slot)


func _equip_from_backpack_index(index: int) -> void:
	InventoryEquipActions.from_backpack_index(self, index)


func _equip_weapon_from_index(index: int) -> void:
	InventoryEquipActions.weapon_from_index(self, index)


func _unequip_gear(slot_id: String) -> void:
	InventoryEquipActions.unequip_gear(self, slot_id)


func _use_consumable(index: int) -> void:
	InventoryUseActions.use_consumable(self, index)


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
