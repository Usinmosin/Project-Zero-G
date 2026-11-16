extends Control

# ==================== 基地界面 ====================
# 基地是纯 UI 场景：持久数据都在 GameState.profile 里，本脚本只负责“展示 + 修改 + 存盘”。
#   profile.stash            仓库（无容量限制）
#   profile.equipped_weapons 4 个武器槽（0/1 长枪，2 手枪，3 近战）
#   profile.backpack         背包（有容积/负重限制，复用 Inventory 节点做校验）
# 任何改动都会先标记为“未保存”，只在出击 / 退出 / 手动保存时写盘。
# 这样“读取某个栏位”不会被自动存档悄悄覆盖，手动多栏位才有意义。

const PLAYER_LAYOUT_PATH := "res://data/equipment/player_layout.tres"
const SOURCE_STASH := "stash"
const SOURCE_BACKPACK := "backpack"

@onready var _backpack_model: Inventory = %BackpackModel
@onready var _stash_zone: ItemDropZone = %StashZone
@onready var _backpack_zone: ItemDropZone = %BackpackZone
@onready var _stash_list: VBoxContainer = %StashList
@onready var _stash_empty: Label = %StashEmpty
@onready var _stash_value_label: Label = %StashValueLabel
@onready var _backpack_list: VBoxContainer = %BackpackList
@onready var _backpack_empty: Label = %BackpackEmpty
@onready var _backpack_info: Label = %BackpackInfo
@onready var _map_list: ItemList = %MapList
@onready var _map_info: Label = %MapInfo
@onready var _launch_button: Button = %LaunchButton
@onready var _level_label: Label = %LevelLabel
@onready var _stats_label: Label = %StatsLabel
@onready var _currency_label: Label = %CurrencyLabel
@onready var _status: Label = %StatusLabel
@onready var _save_panel: SaveLoadPanel = %SavePanel
@onready var _settings_menu: CanvasLayer = %SettingsMenu
@onready var _merchant_panel = %MerchantPanel
@onready var _title_label: Label = %TitleLabel
@onready var _gear_row: HBoxContainer = %GearSlotsRow

var _slots: Array[WeaponSlot] = []
var _gear_views: Dictionary = {}
var _gear_layout: EquipmentLayoutData = null
var _maps: Array[MapData] = []
var _selected_map: MapData = null
var _active_slot: int = 0
var _dirty: bool = false
var _container_menu: PopupMenu = null
var _container_menu_stack: ItemStack = null
var _store_sources: Array = []
var _store_source: String = ""
var _store_index: int = -1
var _music_panel: MusicPlayerPanel = null
var _character_panel: CharacterPanel = null
var _medical_terminal: MedicalTerminalPanel = null
var _workstation: WorkstationPanel = null


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	MusicManager.play("base")
	ItemUI.close_all()
	UiState.clear()

	_music_panel = MusicPlayerPanel.new()
	add_child(_music_panel)
	_character_panel = CharacterPanel.new()
	add_child(_character_panel)
	_medical_terminal = MedicalTerminalPanel.new(self)
	add_child(_medical_terminal)
	_workstation = WorkstationPanel.new(self)
	add_child(_workstation)

	# 顶栏设施菜单，避免按钮把顶栏挤出屏幕
	var top_hbox := $Margin/Layout/TopBar/TopMargin/TopHBox
	var facility := MenuButton.new()
	facility.text = "设施"
	facility.custom_minimum_size = Vector2(0, 36)
	var popup := facility.get_popup()
	popup.add_item("角色", 0)
	popup.add_item("医疗终端", 1)
	popup.add_item("工作台", 2)
	popup.add_item("商人", 3)
	popup.add_item("音乐", 4)
	popup.id_pressed.connect(_on_facility_selected)
	top_hbox.add_child(facility)
	top_hbox.move_child(facility, %MerchantButton.get_index())
	%MerchantButton.visible = false

	# 从 Raid 返回时沿用同一个存档栏位
	_active_slot = GameState.active_save_slot

	# 四个武器槽：0/1 长枪，2 手枪，3 近战
	var slot_nodes: Array = [%Slot0, %Slot1, %Slot2, %Slot3]
	_slots.assign(slot_nodes)
	for slot in _slots:
		slot.clicked.connect(_on_slot_clicked)
		slot.context_requested.connect(_on_slot_context)
		slot.drop_received.connect(_on_weapon_dropped)

	_build_gear_slots()

	_stash_zone.dropped.connect(_on_zone_dropped)
	_backpack_zone.dropped.connect(_on_zone_dropped)

	%LaunchButton.pressed.connect(_on_launch_pressed)
	%SaveButton.pressed.connect(_on_save_pressed)
	%SettingsButton.pressed.connect(_on_settings_pressed)
	%MerchantButton.pressed.connect(_on_merchant_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	_map_list.item_selected.connect(_on_map_selected)

	_settings_menu.back_pressed.connect(_on_settings_back)
	_save_panel.save_requested.connect(_on_save_slot)
	_save_panel.load_requested.connect(_on_load_slot)
	_merchant_panel.data_changed.connect(_on_merchant_changed)
	_merchant_panel.closed.connect(_on_merchant_closed)

	_load_maps()
	_apply_skin()
	_refresh_all()
	_set_status("基地已就绪：单击物品转移，Shift+单击只转移 1 个，也可以拖拽。选择地图后点击“出击”。")


# ==================== 界面皮肤（CC0 贴图）====================
func _apply_skin() -> void:
	UiSkin.add_background(self, UiSkin.MENU_BG, 0.3)
	UiSkin.fade_color_rect(get_node_or_null("Background") as ColorRect, 0.6)
	for path in ["Margin/Layout/MainRow/StashZone", "Margin/Layout/MainRow/LoadoutPanel"]:
		var panel := get_node_or_null(path) as PanelContainer
		UiSkin.style_panel(panel, Color(0.24, 0.28, 0.35))
	var top_bar := get_node_or_null("Margin/Layout/TopBar") as PanelContainer
	UiSkin.style_panel(top_bar, Color(0.3, 0.34, 0.42))


# ==================== 刷新 ====================
func _refresh_all() -> void:
	if GameState.profile == null:
		_set_status("错误：没有加载到玩家档案。")
		return
	_refresh_header()
	_refresh_slots()
	_refresh_stash()
	_refresh_backpack()
	_refresh_gear()
	_refresh_map_info()


func _refresh_header() -> void:
	_title_label.text = "撤离准备 · 基地" + ("　·　有未保存改动" if _dirty else "")
	_level_label.text = "总等级 %d" % _total_level()
	var stats: Dictionary = GameState.profile.stats
	_stats_label.text = "行动 %d · 撤离 %d · 击杀 %d" % [
		int(stats.get("raids", 0)),
		int(stats.get("extractions", 0)),
		int(stats.get("kills", 0)),
	]
	_currency_label.text = "资金 ¥%d" % int(GameState.profile.currency)
	_stash_value_label.text = "估值 ¥%d" % _stack_value(GameState.profile.stash)


func _refresh_slots() -> void:
	for i in range(_slots.size()):
		var stack: ItemStack = null
		if i < GameState.profile.equipped_weapons.size():
			stack = GameState.profile.equipped_weapons[i]
		_slots[i].set_stack(stack)


func _refresh_stash() -> void:
	_clear_rows(_stash_list)
	var stash: Array = GameState.profile.stash
	for i in range(stash.size()):
		var stack: ItemStack = stash[i]
		if stack == null or stack.item == null:
			continue
		_add_row(_stash_list, SOURCE_STASH, i, stack, _stash_zone)
	_stash_empty.visible = _stash_list.get_child_count() == 0


func _refresh_backpack() -> void:
	_clear_rows(_backpack_list)
	var items := _backpack_model.items
	for i in range(items.size()):
		var stack: ItemStack = items[i]
		if stack == null or stack.item == null:
			continue
		_add_row(_backpack_list, SOURCE_BACKPACK, i, stack, _backpack_zone)
	_backpack_empty.visible = items.is_empty()

	var overweight := _backpack_model.is_overweight()
	_backpack_info.text = "容积 %.1f / %.1f    负重 %.1f / %.1f%s" % [
		_backpack_model.get_total_volume(),
		_backpack_model.max_volume,
		_backpack_model.get_total_weight(),
		_backpack_model.max_weight,
		"  （超重）" if overweight else "",
	]
	_backpack_info.add_theme_color_override(
		"font_color",
		Color(1.0, 0.45, 0.4) if overweight else Color(0.78, 0.82, 0.88)
	)


# ==================== 装备栏（服装 / 护甲） ====================
func _build_gear_slots() -> void:
	_gear_layout = load(PLAYER_LAYOUT_PATH) as EquipmentLayoutData
	if _gear_layout == null:
		push_warning("Base: 找不到玩家装备栏布局 " + PLAYER_LAYOUT_PATH)
		return

	for child in _gear_row.get_children():
		_gear_row.remove_child(child)
		child.queue_free()
	_gear_views.clear()

	var scene := load("res://scenes/ui/gear_slot.tscn") as PackedScene
	for slot in _gear_layout.get_slots_sorted():
		var view := scene.instantiate() as GearSlotView
		_gear_row.add_child(view)
		view.setup(slot)
		view.clicked.connect(_on_gear_clicked)
		view.context_requested.connect(_on_gear_context)
		view.drop_received.connect(_on_gear_dropped)
		_gear_views[slot.id] = view


func _refresh_gear() -> void:
	var equipment: Dictionary = GameState.profile.equipment
	for slot_id in _gear_views:
		var view: GearSlotView = _gear_views[slot_id]
		var stack = equipment.get(slot_id)
		view.set_stack(stack as ItemStack)
		view.set_blocked(EquipmentRules.is_slot_blocked(equipment, slot_id))


func _on_gear_clicked(slot_id: String) -> void:
	_unequip_gear_to_stash(slot_id)


func _unequip_gear_to_stash(slot_id: String) -> void:
	var stack = GameState.profile.equipment.get(slot_id) as ItemStack
	if stack == null:
		return
	GameState.profile.equipment.erase(slot_id)
	GameState.profile.stash.append(stack)
	_set_status("已卸下 %s 到仓库。" % stack.item.display_name)
	_persist()


func _on_gear_dropped(slot_id: String, data: Dictionary) -> void:
	if _gear_layout == null:
		return
	var slot := _gear_layout.find_slot(slot_id)
	if slot == null:
		return

	var stack = data.get("stack") as ItemStack
	if stack == null or stack.item == null:
		return
	if not slot.accepts(stack.item):
		_set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return
	if not EquipmentRules.can_accept(GameState.profile.equipment, _gear_layout, slot_id, stack):
		var reason := EquipmentRules.blocked_reason(GameState.profile.equipment, slot_id)
		_set_status(reason if reason != "" else "这件装备无法放入该槽位。")
		return

	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if source == SOURCE_STASH:
		var stash: Array = GameState.profile.stash
		if index < 0 or index >= stash.size():
			return
		stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		var items := _backpack_model.items
		if index < 0 or index >= items.size():
			return
		items.remove_at(index)
	else:
		return

	_place_gear(slot_id, stack)
	_set_status("已装备 %s。" % stack.item.display_name)
	_persist()


func _place_gear(slot_id: String, stack: ItemStack) -> void:
	var old_stack = GameState.profile.equipment.get(slot_id) as ItemStack
	GameState.profile.equipment[slot_id] = stack
	if old_stack != null:
		_add_to_stash(old_stack.item, old_stack.count, old_stack.weapon_state)


func _refresh_map_info() -> void:
	if _selected_map == null:
		_map_info.text = "请选择一张地图。"
		_launch_button.disabled = true
		return
	_launch_button.disabled = false
	_map_info.text = "%s\n时限 %d 分钟 · 敌人 %d ~ %d 个\n撤离点需停留 %.0f 秒" % [
		_selected_map.display_name,
		int(_selected_map.raid_time_limit / 60.0),
		_selected_map.enemy_count_range.x,
		_selected_map.enemy_count_range.y,
		_selected_map.extraction_hold_time,
	]


func _add_row(parent: VBoxContainer, source: String, index: int, stack: ItemStack, zone: ItemDropZone) -> void:
	var row := BaseItemRow.new()
	row.drop_zone = zone
	row.setup(source, index, stack)
	row.row_pressed.connect(_on_row_pressed)
	row.context_requested.connect(_on_row_context)
	row.reload_requested.connect(_on_row_reload_requested)
	parent.add_child(row)


func _clear_rows(parent: VBoxContainer) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# ==================== 读档 / 地图 ====================
func _load_maps() -> void:
	_maps.clear()
	_maps.assign(ContentRegistry.all_maps())
	if _maps.is_empty():
		push_error("Base: ContentRegistry 没有注册任何地图")
		return
	_refresh_map_list()


func _refresh_map_list() -> void:
	_map_list.clear()
	var first_unlocked := -1
	for i in range(_maps.size()):
		var map := _maps[i]
		var unlocked := _is_map_unlocked(map)
		var text := map.display_name
		if not unlocked:
			text += "（未解锁：需要总等级 %d）" % map.min_level
		_map_list.add_item(text)
		_map_list.set_item_disabled(i, not unlocked)
		if unlocked and first_unlocked == -1:
			first_unlocked = i

	if first_unlocked == -1:
		_selected_map = null
		return
	_map_list.select(first_unlocked)
	_selected_map = _maps[first_unlocked]


func _is_map_unlocked(map: MapData) -> bool:
	# 地图开放只由 min_level 决定；unlocked_maps 保留为旧档兼容字段，不再作为硬白名单
	return _total_level() >= map.min_level


func _on_map_selected(index: int) -> void:
	if index < 0 or index >= _maps.size():
		return
	_selected_map = _maps[index]
	_refresh_map_info()


# ==================== 玩家操作：点击 ====================
func _on_row_pressed(source: String, index: int) -> void:
	if source == SOURCE_STASH:
		_quick_from_stash(index)
	elif source == SOURCE_BACKPACK:
		var amount := 1 if Input.is_key_pressed(KEY_SHIFT) else -1
		_move_backpack_to_stash(index, amount)


func _quick_from_stash(index: int) -> void:
	var stash: Array = GameState.profile.stash
	if index < 0 or index >= stash.size():
		return
	var stack: ItemStack = stash[index]
	if stack == null or stack.item == null:
		return

	if stack.item is WeaponData:
		_equip_from_stash(index)
		return

	var amount := 1 if Input.is_key_pressed(KEY_SHIFT) else -1
	_move_stash_to_backpack(index, amount)


func _on_slot_clicked(slot_index: int) -> void:
	_unequip_slot_to_stash(slot_index)


# ==================== 右键菜单 ====================
func _on_row_context(source: String, index: int) -> void:
	_open_context(_stack_for_context(source, index), source, index)


func _on_slot_context(slot_index: int) -> void:
	_open_context(_stack_for_context("slot", slot_index), "slot", slot_index)


func _on_gear_context(slot_id: String) -> void:
	_open_context(_stack_for_context("gear:" + slot_id, -1), "gear:" + slot_id, -1)


func _stack_for_context(source: String, index: int) -> ItemStack:
	if source == SOURCE_STASH:
		var stash: Array = GameState.profile.stash
		if index >= 0 and index < stash.size():
			return stash[index]
	elif source == SOURCE_BACKPACK:
		var items := _backpack_model.items
		if index >= 0 and index < items.size():
			return items[index]
	elif source == "slot":
		if index >= 0 and index < GameState.profile.equipped_weapons.size():
			return GameState.profile.equipped_weapons[index]
	elif source.begins_with("gear:"):
		return GameState.profile.equipment.get(source.substr(5)) as ItemStack
	return null


func _open_context(stack: ItemStack, source: String, index: int) -> void:
	if stack == null or stack.item == null:
		return

	var actions: Array = []
	if source == "slot" or source.begins_with("gear:"):
		actions = ["unequip", "view", "drop"]
		if stack.item is WeaponData:
			var wd_slot := stack.item as WeaponData
			if not wd_slot.is_melee():
				actions = ["unequip", "unload", "reload", "change_ammo", "repair", "rename", "view", "drop"]
			else:
				actions = ["unequip", "repair", "rename", "view", "drop"]
		elif stack.item is GearData:
			actions = ["unequip", "repair", "view", "drop"]
			if stack.is_container():
				actions.insert(1, "open_container")
	else:
		if stack.item is WeaponData:
			var wd := stack.item as WeaponData
			if wd.is_melee():
				actions = ["equip", "repair", "rename", "view", "drop"]
			else:
				actions = ["equip", "unload", "reload", "change_ammo", "repair", "rename", "view", "drop"]
		elif stack.item is GearData:
			actions = ["equip", "repair", "view", "drop"]
			if stack.is_container():
				actions.insert(1, "open_container")
			if _worn_container_stacks().size() > 0:
				actions.insert(1, "store_container")
		else:
			actions = ["view", "drop"]

	ItemUI.open_context(stack, actions, _on_context_action.bind(source, index))


func _on_context_action(action: String, _stack: ItemStack, source: String, index: int) -> void:
	match action:
		"equip":
			_context_equip(source, index)
		"unequip":
			_context_unequip(source, index)
		"unload":
			_context_unload(source, index)
		"rename_done":
			_persist()
			_refresh_all()
		"repair":
			_context_repair(source, index)
		"change_ammo":
			_context_change_ammo(source, index)
		"reload":
			_context_reload(source, index)
		"drop":
			_context_drop(source, index)
		"open_container":
			_context_open_container(source, index)
		"store_container":
			_context_store_in_container(source, index)


func _context_equip(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or stack.item == null:
		return

	if stack.item is WeaponData:
		var slot_index := _find_slot_for(stack.item as WeaponData)
		_on_weapon_dropped(slot_index, {"source": source, "index": index, "stack": stack})
	elif stack.item is GearData and _gear_layout != null:
		for slot in _gear_layout.get_slots_sorted():
			if slot.accepts(stack.item):
				_on_gear_dropped(slot.id, {"source": source, "index": index, "stack": stack})
				return
		_set_status("没有合适的装备槽。")


func _context_unequip(source: String, index: int) -> void:
	if source == "slot":
		_unequip_slot_to_stash(index)
	elif source.begins_with("gear:"):
		_unequip_gear_to_stash(source.substr(5))


# ==================== 武器弹匣：退出 / 装填 ====================
func _weapon_ammo_id(wd: WeaponData) -> String:
	return ContentRegistry.find_ammo_id_for_caliber(wd.caliber)


func _ensure_weapon_state(stack: ItemStack) -> WeaponState:
	var wd := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if wd != null:
		stack.weapon_state.magazine_ammo = clampi(stack.weapon_state.magazine_ammo, 0, wd.max_ammo)
		if stack.weapon_state.magazine_ammo > 0 and stack.weapon_state.loaded_ammo_id == "":
			stack.weapon_state.loaded_ammo_id = _weapon_ammo_id(wd)
		stack.weapon_state.current_durability = clampf(
			stack.weapon_state.current_durability, 0.0, wd.max_durability
		)
	return stack.weapon_state


func _context_unload(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	if ws.magazine_ammo <= 0:
		_set_status("%s 的弹匣是空的。" % wd.display_name)
		return
	var ammo_id := ws.loaded_ammo_id
	if ammo_id == "":
		ammo_id = _weapon_ammo_id(wd)
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null or ammo.item_type != ItemData.ItemType.AMMO:
		_set_status("找不到 %s 对应的弹药。" % wd.display_name)
		return
	var count := ws.magazine_ammo
	var dest := _store_ammo(ammo, count, source)
	if dest == "":
		_set_status("背包和仓库都没有空间退出弹匣。")
		return
	ws.magazine_ammo = 0
	ws.loaded_ammo_id = ""
	_set_status("已从 %s 退出 %d 发到%s。" % [wd.display_name, count, dest])
	_persist()


func _context_reload(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var ws := _ensure_weapon_state(stack)
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		_set_status("%s 弹匣已满。" % wd.display_name)
		return
	var ammo_id := _weapon_ammo_id(wd)
	if ammo_id == "":
		_set_status("%s 没有配置口径。" % wd.display_name)
		return
	var consumed := _consume_ammo(ammo_id, needed, source)
	if consumed <= 0:
		_set_status("没有可用的 %s 弹药。" % wd.display_name)
		return
	ws.magazine_ammo += consumed
	ws.loaded_ammo_id = ammo_id
	_set_status("已为 %s 装填 %d 发。" % [wd.display_name, consumed])
	_persist()


# 拖拽弹药到武器行：只消耗被拖的那一堆
func _on_row_reload_requested(weapon_source: String, weapon_index: int, data: Dictionary) -> void:
	var weapon_stack := _stack_for_context(weapon_source, weapon_index)
	if weapon_stack == null or not (weapon_stack.item is WeaponData):
		return
	var ammo_source := str(data.get("source", ""))
	var ammo_index := int(data.get("index", -1))
	var ammo_stack: ItemStack = data.get("stack")
	if ammo_stack == null or ammo_stack.item == null:
		return
	if ammo_source not in [SOURCE_STASH, SOURCE_BACKPACK]:
		return
	if _stack_for_context(ammo_source, ammo_index) != ammo_stack:
		return

	var wd := weapon_stack.item as WeaponData
	var ws := _ensure_weapon_state(weapon_stack)
	var ammo_id := _weapon_ammo_id(wd)
	if ammo_stack.item.id != ammo_id or ammo_stack.item.item_type != ItemData.ItemType.AMMO:
		_set_status("口径不匹配：%s 需要 %s。" % [wd.display_name, wd.caliber])
		return
	var capacity := AttachmentService.get_effective_mag_capacity(wd, ws)
	var needed := capacity - ws.magazine_ammo
	if needed <= 0:
		_set_status("%s 弹匣已满。" % wd.display_name)
		return

	var take := mini(needed, ammo_stack.count)
	ammo_stack.count -= take
	if ammo_stack.count <= 0:
		_remove_stack_exact(ammo_source, ammo_index, ammo_stack)
	ws.magazine_ammo += take
	ws.loaded_ammo_id = ammo_id
	_set_status("已用 %s 为 %s 装填 %d 发。" % [ammo_stack.item.display_name, wd.display_name, take])
	_persist()


func _container_stacks(source: String) -> Array:
	if source == SOURCE_STASH:
		return GameState.profile.stash
	if source == SOURCE_BACKPACK:
		return _backpack_model.items
	return []


func _remove_stack_exact(source: String, index: int, stack: ItemStack) -> void:
	var arr := _container_stacks(source)
	if index >= 0 and index < arr.size() and arr[index] == stack:
		arr.remove_at(index)


func _store_ammo(item: ItemData, count: int, preferred_source: String) -> String:
	if count <= 0:
		return ""
	if preferred_source == SOURCE_BACKPACK:
		if _backpack_model.can_add(item, count):
			if _backpack_model.add(item, count) == 0:
				return "背包"
	elif preferred_source == SOURCE_STASH:
		_add_to_stash(item, count, null)
		return "仓库"
	# 槽位/其他来源，或背包满：优先背包，再退到仓库
	if _backpack_model.can_add(item, count):
		if _backpack_model.add(item, count) == 0:
			return "背包"
	_add_to_stash(item, count, null)
	return "仓库"


func _consume_ammo(ammo_id: String, amount: int, preferred_source: String) -> int:
	if ammo_id == "" or amount <= 0:
		return 0
	var order: Array[String] = [SOURCE_BACKPACK, SOURCE_STASH]
	if preferred_source == SOURCE_STASH:
		order = [SOURCE_STASH, SOURCE_BACKPACK]
	var remaining := amount
	for source in order:
		var arr := _container_stacks(source)
		var i := 0
		while i < arr.size() and remaining > 0:
			var s: ItemStack = arr[i]
			if s != null and s.item != null and s.item.id == ammo_id and s.count > 0:
				var take := mini(remaining, s.count)
				s.count -= take
				remaining -= take
				if s.count <= 0:
					arr.remove_at(i)
					continue
			i += 1
	return amount - remaining


func _context_change_ammo(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if wd.is_melee():
		return
	var ids: Array[String] = []
	var state := stack.weapon_state
	for id in ContentRegistry.get_ammo_ids_for_caliber(wd.caliber):
		if _profile_ammo_count(id) > 0 or (state != null and state.loaded_ammo_id == id):
			ids.append(id)
	ItemUI.open_ammo_picker(stack, ids, _apply_ammo_choice.bind(stack))


func _apply_ammo_choice(ammo_id: String, stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	var state := stack.weapon_state
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo == null or ammo.caliber != wd.caliber:
		return
	if state.loaded_ammo_id == ammo_id and state.magazine_ammo > 0:
		state.preferred_ammo_id = ammo_id
		_persist()
		_refresh_all()
		return
	var available := _profile_ammo_count(ammo_id)
	if available <= 0:
		_set_status("没有 %s 备弹。" % ammo.display_name)
		return
	var capacity := AttachmentService.get_effective_mag_capacity(wd, state)
	var load_count := mini(available, capacity)
	var old_id := state.loaded_ammo_id
	var old_count := state.magazine_ammo
	if old_count > 0 and old_id != "":
		_add_profile_ammo(old_id, old_count)
	_remove_profile_ammo(ammo_id, load_count)
	state.magazine_ammo = load_count
	state.loaded_ammo_id = ammo_id
	state.preferred_ammo_id = ammo_id
	_set_status("已换弹种：%s ×%d。" % [ammo.display_name, load_count])
	_persist()
	_refresh_all()


func _profile_ammo_count(ammo_id: String) -> int:
	if GameState.profile == null:
		return 0
	var total := 0
	for list in [GameState.profile.stash, GameState.profile.backpack]:
		for stack in list:
			if stack != null and stack.item != null and stack.item.id == ammo_id:
				total += stack.count
	return total


func _remove_profile_ammo(ammo_id: String, count: int) -> void:
	if GameState.profile == null:
		return
	var remaining := count
	for list in [GameState.profile.stash, GameState.profile.backpack]:
		var i := 0
		while i < list.size() and remaining > 0:
			var stack: ItemStack = list[i]
			if stack == null or stack.item == null or stack.item.id != ammo_id:
				i += 1
				continue
			var take := mini(stack.count, remaining)
			stack.count -= take
			remaining -= take
			if stack.count <= 0:
				list.remove_at(i)
				continue
			i += 1


func _add_profile_ammo(ammo_id: String, count: int) -> void:
	if GameState.profile == null or count <= 0:
		return
	var data := ContentRegistry.get_item(ammo_id)
	if data == null:
		return
	var stack := ItemStack.new()
	stack.item = data
	stack.count = count
	GameState.profile.stash.append(stack)


func _context_repair(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null:
		return
	if stack.item is WeaponData:
		var wd := stack.item as WeaponData
		if stack.weapon_state == null:
			stack.weapon_state = WeaponState.new()
		var current := stack.weapon_state.current_durability
		if current >= wd.max_durability:
			_set_status("%s 耐久已满。" % stack.get_display_name())
			return
		var weapon_cost := int(ceil((wd.max_durability - current) * 2.0))
		if GameState.profile.currency < weapon_cost:
			_set_status("修理 %s 需要 ¥%d，资金不足。" % [stack.get_display_name(), weapon_cost])
			return
		GameState.profile.currency -= weapon_cost
		stack.weapon_state.current_durability = wd.max_durability
		_set_status("已修理 %s，花费 ¥%d（耐久上限不变）。" % [stack.get_display_name(), weapon_cost])
		_persist()
		_refresh_all()
		return
	if not (stack.item is GearData):
		return
	var gear := stack.item as GearData
	var current := stack.get_gear_durability(gear)
	if current >= gear.max_durability:
		_set_status("%s 耐久已满。" % stack.get_display_name())
		return
	var cost := int(ceil((gear.max_durability - current) * 2.0))
	if GameState.profile.currency < cost:
		_set_status("修理 %s 需要 ¥%d，资金不足。" % [stack.get_display_name(), cost])
		return
	GameState.profile.currency -= cost
	stack.durability = gear.max_durability
	_set_status("已修理 %s，花费 ¥%d。" % [stack.get_display_name(), cost])
	_persist()
	_refresh_all()


func _context_drop(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or stack.item == null:
		return

	if source == SOURCE_STASH:
		GameState.profile.stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		_backpack_model.items.remove_at(index)
	elif source == "slot":
		GameState.profile.equipped_weapons[index] = null
	elif source.begins_with("gear:"):
		GameState.profile.equipment.erase(source.substr(5))
	else:
		return

	_set_status("已丢弃 %s（灰盒占位）。" % stack.item.display_name)
	_persist()
	_refresh_all()


# ==================== 装备 / 卸下 ====================
func _equip_from_stash(stash_index: int) -> void:
	var stash: Array = GameState.profile.stash
	if stash_index < 0 or stash_index >= stash.size():
		return
	var stack: ItemStack = stash[stash_index]
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData
	var slot_index := _find_slot_for(wd)
	stash.remove_at(stash_index)
	_place_in_slot(slot_index, stack)
	_set_status("已装备 %s 到槽位 %d。" % [wd.display_name, slot_index + 1])
	_persist()


func _find_slot_for(wd: WeaponData) -> int:
	if wd.is_melee():
		return 3
	if wd.is_pistol():
		return 2
	if wd.weapon_class == WeaponData.WeaponClass.LONG:
		if GameState.profile.equipped_weapons[0] == null:
			return 0
		if GameState.profile.equipped_weapons[1] == null:
			return 1
		return 0
	return -1


func _place_in_slot(slot_index: int, stack: ItemStack) -> void:
	var old_stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	GameState.profile.equipped_weapons[slot_index] = stack
	if old_stack != null:
		GameState.profile.stash.append(old_stack)


func _unequip_slot_to_stash(slot_index: int) -> void:
	var stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	if stack == null or stack.item == null:
		return
	GameState.profile.equipped_weapons[slot_index] = null
	_add_to_stash(stack.item, stack.count, stack.weapon_state)
	_set_status("已卸下 %s 到仓库。" % stack.item.display_name)
	_persist()


func _unequip_slot_to_backpack(slot_index: int) -> void:
	var stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	if stack == null or stack.item == null:
		return
	var err: int = _backpack_model.add(stack.item, 1, stack.weapon_state)
	if err != 0:
		_set_status("背包放不下，武器仍留在槽位。")
		return
	GameState.profile.equipped_weapons[slot_index] = null
	_set_status("已把 %s 放进背包。" % stack.item.display_name)
	_persist()


func _slot_accepts(slot_index: int, item: ItemData) -> bool:
	var wd := item as WeaponData
	if wd == null:
		return false
	if slot_index in [0, 1]:
		return wd.weapon_class == WeaponData.WeaponClass.LONG
	if slot_index == 2:
		return wd.is_pistol()
	if slot_index == 3:
		return wd.is_melee()
	return false


# ==================== 拖拽落点 ====================
func _on_weapon_dropped(slot_index: int, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if source == SOURCE_STASH:
		_assign_stash_to_slot(index, slot_index)
	elif source == SOURCE_BACKPACK:
		_assign_backpack_to_slot(index, slot_index)
	elif source.begins_with("slot"):
		_swap_slots(int(source.substr(4)), slot_index)


func _on_zone_dropped(zone: String, data: Dictionary) -> void:
	var source := str(data.get("source", ""))
	var index := int(data.get("index", -1))

	if zone == "stash":
		if source == SOURCE_BACKPACK:
			_move_backpack_to_stash(index, -1)
		elif source.begins_with("slot"):
			_unequip_slot_to_stash(int(source.substr(4)))
		elif source == "gear":
			_unequip_gear_to_stash(str(data.get("slot_id", "")))
	elif zone == "backpack":
		if source == SOURCE_STASH:
			_move_stash_to_backpack(index, -1)
		elif source.begins_with("slot"):
			_unequip_slot_to_backpack(int(source.substr(4)))


func _assign_stash_to_slot(stash_index: int, slot_index: int) -> void:
	var stash: Array = GameState.profile.stash
	if stash_index < 0 or stash_index >= stash.size():
		return
	var stack: ItemStack = stash[stash_index]
	if stack == null or not (stack.item is WeaponData):
		_set_status("这个槽位只能放武器。")
		return
	if not _slot_accepts(slot_index, stack.item):
		_set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return
	stash.remove_at(stash_index)
	_place_in_slot(slot_index, stack)
	_set_status("已装备 %s 到槽位 %d。" % [stack.item.display_name, slot_index + 1])
	_persist()


func _assign_backpack_to_slot(bp_index: int, slot_index: int) -> void:
	var items := _backpack_model.items
	if bp_index < 0 or bp_index >= items.size():
		return
	var stack: ItemStack = items[bp_index]
	if stack == null or not (stack.item is WeaponData):
		_set_status("这个槽位只能放武器。")
		return
	if not _slot_accepts(slot_index, stack.item):
		_set_status("%s 不能放进这个槽位。" % stack.item.display_name)
		return

	items.remove_at(bp_index)
	var old_stack: ItemStack = GameState.profile.equipped_weapons[slot_index]
	GameState.profile.equipped_weapons[slot_index] = stack
	if old_stack != null:
		# 换下来的武器先塞回背包，塞不下就回仓库
		if _backpack_model.add(old_stack.item, 1, old_stack.weapon_state) != 0:
			GameState.profile.stash.append(old_stack)
	_set_status("已从背包装备 %s 到槽位 %d。" % [stack.item.display_name, slot_index + 1])
	_persist()


func _swap_slots(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot:
		return
	var from_stack: ItemStack = GameState.profile.equipped_weapons[from_slot]
	if from_stack == null or from_stack.item == null:
		return
	if not _slot_accepts(to_slot, from_stack.item):
		_set_status("%s 不能放进这个槽位。" % from_stack.item.display_name)
		return
	GameState.profile.equipped_weapons[from_slot] = GameState.profile.equipped_weapons[to_slot]
	GameState.profile.equipped_weapons[to_slot] = from_stack
	_set_status("已交换槽位 %d 和 %d。" % [from_slot + 1, to_slot + 1])
	_persist()


# ==================== 仓库 <-> 背包 ====================
func _move_stash_to_backpack(stash_index: int, amount: int) -> void:
	var stash: Array = GameState.profile.stash
	if stash_index < 0 or stash_index >= stash.size():
		return
	var stack: ItemStack = stash[stash_index]
	if stack == null or stack.item == null:
		return
	var want := stack.count if amount < 0 else mini(amount, stack.count)
	if want <= 0:
		return

	if _backpack_model.add(stack.item, want, stack.weapon_state) != 0:
		_set_status("背包容积或负重不足，%s 放不进去。" % stack.item.display_name)
		return

	stack.count -= want
	if stack.count <= 0:
		stash.remove_at(stash_index)
	_set_status("已放入背包：%s ×%d。" % [stack.item.display_name, want])
	_persist()


func _move_backpack_to_stash(bp_index: int, amount: int) -> void:
	var items := _backpack_model.items
	if bp_index < 0 or bp_index >= items.size():
		return
	var stack: ItemStack = items[bp_index]
	if stack == null or stack.item == null:
		return
	var want := stack.count if amount < 0 else mini(amount, stack.count)
	if want <= 0:
		return

	_add_to_stash(stack.item, want, stack.weapon_state)
	stack.count -= want
	if stack.count <= 0:
		items.remove_at(bp_index)
	_set_status("已从背包取出：%s ×%d。" % [stack.item.display_name, want])
	_persist()


# 往仓库加物品（自动按 max_stack 合并）
func _add_to_stash(item: ItemData, count: int, weapon_state: WeaponState) -> void:
	var stash: Array = GameState.profile.stash
	if item.max_stack > 1:
		for s in stash:
			if s.item == item and s.count < item.max_stack:
				var space: int = int(item.max_stack) - int(s.count)
				var add := mini(space, count)
				s.count += add
				count -= add
				if count <= 0:
					return
	while count > 0:
		var n := mini(item.max_stack, count)
		var st := ItemStack.new()
		st.item = item
		st.count = n
		if weapon_state != null and n == count:
			st.weapon_state = weapon_state
		stash.append(st)
		count -= n


# ==================== 存盘 ====================
# 只标记“脏”，真正写盘交给 _flush_save()
func _persist() -> void:
	if GameState.profile == null:
		return
	_sync_backpack_to_profile()
	_dirty = true
	_refresh_all()


# 把当前档案写入指定栏位（默认当前栏位）
func _flush_save(slot: int = -1) -> bool:
	if GameState.profile == null:
		return false
	var target := _active_slot if slot < 0 else slot
	_sync_backpack_to_profile()
	if not SaveSystem.save(GameState.profile, target):
		return false
	_active_slot = target
	GameState.active_save_slot = target
	_dirty = false
	_refresh_all()
	return true


func _sync_backpack_to_profile() -> void:
	GameState.profile.backpack = GameState._copy_stacks(_backpack_model.items, false)


func _reload_backpack_from_profile() -> void:
	_backpack_model.items = GameState._copy_stacks(GameState.profile.backpack, false)


# ==================== 存档栏位 ====================
func _on_save_pressed() -> void:
	_flush_save()
	_save_panel.open("存档管理 · 基地")


func _on_save_slot(slot: int) -> void:
	if GameState.profile == null:
		return
	if _flush_save(slot):
		_set_status("已保存到栏位 %d。" % (slot + 1))
	else:
		_set_status("保存失败：无法写入栏位 %d。" % (slot + 1))
	_save_panel.refresh()


func _on_load_slot(slot: int) -> void:
	var loaded: Profile = SaveSystem.load_profile(slot)
	if loaded == null:
		_set_status("栏位 %d 没有存档。" % (slot + 1))
		return
	GameState.profile = loaded
	_active_slot = slot
	GameState.active_save_slot = slot
	_dirty = false
	_reload_backpack_from_profile()
	_refresh_map_list()
	_refresh_all()
	_save_panel.refresh()
	_set_status("已读取栏位 %d 的存档。" % (slot + 1))


# ==================== 出击 ====================
func _on_launch_pressed() -> void:
	if _selected_map == null:
		_set_status("请先选择一张地图。")
		return
	if _selected_map.scene == null:
		_set_status("地图 %s 还没有绑定场景。" % _selected_map.display_name)
		return
	if not _has_equipped_weapon():
		push_warning("Base: 未装备武器，仍允许出击（进入后自行拾取/搜刮）")

	# 出击前先落盘，begin_raid 还会再写一次“进图备份”
	if not _flush_save():
		push_warning("Base: 出击前写盘失败，将只依赖进图备份")
	if not GameState.begin_raid(_selected_map, _active_slot):
		_set_status("出击失败：无法建立行动快照。")
		return

	_set_status("正在进入 %s ..." % _selected_map.display_name)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	SceneManager.change_scene(_selected_map.scene.resource_path)


func _has_equipped_weapon() -> bool:
	for stack in GameState.profile.equipped_weapons:
		if stack != null and stack.item != null:
			return true
	return false


# ==================== 商人 ====================
func _on_facility_selected(id: int) -> void:
	match id:
		0:
			_character_panel.open()
		1:
			_medical_terminal.open()
		2:
			_workstation.open()
		3:
			_on_merchant_pressed()
		4:
			_music_panel.open()


func _on_merchant_pressed() -> void:
	_merchant_panel.open()


func _on_merchant_changed() -> void:
	_dirty = true
	_refresh_header()


func _on_merchant_closed() -> void:
	_refresh_all()
	_set_status("商人面板已关闭：买卖与好感度会在出击/退出时保存。")


# ==================== 设置 / 退出 ====================
func _on_settings_pressed() -> void:
	_settings_menu.show()


func _on_settings_back() -> void:
	_settings_menu.hide()


func _on_quit_pressed() -> void:
	_flush_save()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneManager.change_scene("res://scenes/ui/main_menu.tscn")


# 直接关窗口（X）时也落盘，避免整备结果丢掉
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_flush_save()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _music_panel != null and _music_panel.visible:
		return  # 音乐面板自己处理 Esc
	if _merchant_panel.visible:
		_merchant_panel.close()
		get_viewport().set_input_as_handled()
	elif _save_panel.visible:
		_save_panel.close()
		get_viewport().set_input_as_handled()
	elif _settings_menu.visible:
		_settings_menu.hide()
		get_viewport().set_input_as_handled()


# ==================== 小工具 ====================
func _set_status(msg: String) -> void:
	_status.text = msg


func _total_level() -> int:
	var total := 0
	for id in GameState.profile.skills:
		var entry = GameState.profile.skills[id]
		if typeof(entry) == TYPE_DICTIONARY:
			total += int(entry.get("level", 0))
	return maxi(total, 1)


func _stack_value(stacks: Array) -> int:
	var total := 0
	for s in stacks:
		if s != null and s.item != null:
			total += s.item.base_value * s.count
	return total

# ==================== 穿着容器（仓库界面）====================
func _worn_container_stacks() -> Array:
	var out: Array = []
	var gear_slots: Dictionary = GameState.profile.equipment
	for slot_id in gear_slots:
		var stack := gear_slots[slot_id] as ItemStack
		if stack != null and stack.is_container():
			out.append(stack)
	return out


func _context_open_container(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or not stack.is_container():
		return
	if _container_menu == null:
		_container_menu = PopupMenu.new()
		_container_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_container_menu)
		_container_menu.id_pressed.connect(_on_container_item_selected)
	_container_menu.clear()
	_container_menu_stack = stack
	for i in range(stack.contents.size()):
		var child := stack.contents[i]
		if child == null or child.item == null:
			continue
		_container_menu.add_item("%s ×%d" % [child.get_display_name(), child.count], i)
	if _container_menu.item_count == 0:
		_container_menu.add_item("（空）", -1)
		_container_menu.set_item_disabled(0, true)
	_container_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(220, 12 * 28)))


func _on_container_item_selected(id: int) -> void:
	if _container_menu_stack == null or id < 0:
		return
	var taken := ItemContainerService.take_at(_container_menu_stack, id)
	if taken == null:
		return
	GameState.profile.stash.append(taken)
	_set_status("从 %s 取出 %s。" % [_container_menu_stack.get_display_name(), taken.item.display_name])
	_persist()
	_refresh_all()


func _context_store_in_container(source: String, index: int) -> void:
	var stack := _stack_for_context(source, index)
	if stack == null or stack.item == null:
		return
	var containers := _worn_container_stacks()
	var usable: Array = []
	for c in containers:
		if ItemContainerService.can_store(c, stack.item, stack.count):
			usable.append(c)
	if usable.is_empty():
		_set_status("没有能放下它的容器。")
		return
	if _container_menu == null:
		_container_menu = PopupMenu.new()
		_container_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_container_menu)
		_container_menu.id_pressed.connect(_on_store_container_selected)
	_container_menu.clear()
	_container_menu_stack = stack
	_store_sources = usable
	for i in range(usable.size()):
		var c: ItemStack = usable[i]
		_container_menu.add_item("%s  %s" % [c.get_display_name(), ItemContainerService.describe(c)], i)
	_store_source = source
	_store_index = index
	_container_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(240, 12 * 28)))


func _on_store_container_selected(id: int) -> void:
	if id < 0 or id >= _store_sources.size():
		return
	var target: ItemStack = _store_sources[id]
	var stack := _stack_for_context(_store_source, _store_index)
	if stack == null or stack.item == null:
		return
	if ItemContainerService.store(target, stack.item, stack.count, stack.weapon_state) != 0:
		_set_status("放不进去。")
		return
	_remove_source_stack(_store_source, _store_index)
	_set_status("已放进 %s。" % target.get_display_name())
	_persist()
	_refresh_all()


func _remove_source_stack(source: String, index: int) -> void:
	if source == SOURCE_STASH:
		GameState.profile.stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		_backpack_model.items.remove_at(index)