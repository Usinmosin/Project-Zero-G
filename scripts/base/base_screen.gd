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
@onready var _gear_row: GridContainer = %GearSlotsRow

var _slots: Array[WeaponSlot] = []
var _gear_parts: Dictionary = {}          # part_id -> GearPartView
var _gear_layout: EquipmentLayoutData = null

const GEAR_PARTS := ["head", "torso", "arms", "legs", "feet", "hands"]
# 部位 -> HealthComponent 命中盒部位（算累赘用）
const PART_HIT := {
	"head": "head",
	"torso": "thorax",
	"arms": "left_arm",
	"legs": "left_leg",
	"feet": "left_leg",
	"hands": "left_arm",
}
var _maps: Array[MapData] = []
var _selected_map: MapData = null
var _active_slot: int = 0
var _dirty: bool = false
var _container_menu: PopupMenu = null
var _container_menu_stack: ItemStack = null
var _store_menu: PopupMenu = null
var _store_sources: Array = []
var _store_source: String = ""
var _store_index: int = -1
var _music_panel: MusicPlayerPanel = null
var _character_panel: CharacterPanel = null
var _medical_terminal: MedicalTerminalPanel = null
var _workstation: WorkstationPanel = null
var _stash_filter: ItemFilterBar = null
var _backpack_filter: ItemFilterBar = null
var _turn_panel: BaseTurnPanel = null
var _turn_label: Label = null
var _wait_button: Button = null
var _insurance_button: Button = null
var _effects_label: Label = null
var _task_panel: TaskPanel = null
var _task_button: Button = null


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

	# 顶栏设施菜单：角色 / 医疗终端 / 工作台 / 音乐；商人单独一个按钮
	var top_hbox := $Margin/Layout/TopBar/TopMargin/TopHBox
	var facility := MenuButton.new()
	facility.text = "设施"
	facility.custom_minimum_size = Vector2(0, 36)
	var popup := facility.get_popup()
	popup.add_item("角色", 0)
	popup.add_item("医疗终端", 1)
	popup.add_item("工作台", 2)
	popup.add_item("音乐", 3)
	popup.id_pressed.connect(_on_facility_selected)
	top_hbox.add_child(facility)
	top_hbox.move_child(facility, %MerchantButton.get_index())
	%MerchantButton.visible = true
	%MerchantButton.text = "商人"

	# 从 Raid 返回时沿用同一个存档栏位
	_active_slot = GameState.active_save_slot
	_build_turn_ui(top_hbox)
	_turn_panel = BaseTurnPanel.new(self)
	add_child(_turn_panel)
	_build_task_ui(top_hbox)
	_task_panel = TaskPanel.new()
	add_child(_task_panel)
	_task_panel.data_changed.connect(_on_task_data_changed)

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
	_style_header()
	_build_item_filters()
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
	_refresh_turn_ui()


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
	BaseEquipmentView.refresh_slots(self)


func _refresh_stash() -> void:
	GameState.prune_invalid_stacks()
	BaseStashView.refresh_stash(self)


func _refresh_backpack() -> void:
	GameState.prune_invalid_stacks()
	BaseStashView.refresh_backpack(self)


# ==================== 装备栏（按身体部位 / 叠加层） ====================
func _build_gear_slots() -> void:
	BaseEquipmentView.build_gear_slots(self)


func _refresh_gear() -> void:
	BaseEquipmentView.refresh_gear(self)


func _on_gear_layer_activated(slot_id: String) -> void:
	BaseEquipmentView.on_gear_layer_activated(self, slot_id)


func _on_gear_layer_context(slot_id: String) -> void:
	BaseEquipmentView.on_gear_layer_context(self, slot_id)


# 把衣服直接拖到某个部位卡片上：按 gear_slot 找到真正要放的槽
func _on_gear_part_dropped(part_id: String, data: Dictionary) -> void:
	BaseEquipmentView.on_gear_part_dropped(self, part_id, data)


func _unequip_gear_to_stash(slot_id: String) -> void:
	BaseEquipmentActions.unequip_gear_to_stash(self, slot_id)


func _on_gear_dropped(slot_id: String, data: Dictionary) -> void:
	BaseEquipmentActions.on_gear_dropped(self, slot_id, data)


# 直接写入某个穿着槽（装备层测试/工具用到）
func _place_gear(slot_id: String, stack: ItemStack) -> void:
	BaseEquipmentActions.place_gear(self, slot_id, stack)


func _refresh_map_info() -> void:
	BaseMapLaunch.refresh_map_info(self)


# 顶栏排版：标题白字带阴影，资金用强调色
func _style_header() -> void:
	var top := "Margin/Layout/TopBar/TopMargin/TopHBox/"
	var title := get_node_or_null(top + "TitleLabel") as Label
	if title != null:
		title.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
		title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		title.add_theme_constant_override("shadow_offset_y", 2)
	var currency := get_node_or_null(top + "CurrencyLabel") as Label
	if currency != null:
		currency.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	var level := get_node_or_null(top + "LevelLabel") as Label
	if level != null:
		level.add_theme_color_override("font_color", Color(0.72, 0.8, 0.9))


# 物品分类 / 排序条：仓库与背包各一条，状态写进 Settings，两个列表一起刷新
func _build_item_filters() -> void:
	BaseStashView.build_filters(self)


func _on_inventory_view_changed(_category: String, _sort_mode: String) -> void:
	BaseStashView.on_inventory_view_changed(self, _category, _sort_mode)


func _add_row(parent: VBoxContainer, source: String, index: int, stack: ItemStack, zone: ItemDropZone) -> void:
	BaseStashView.add_row(self, parent, source, index, stack, zone)


func _clear_rows(parent: VBoxContainer) -> void:
	BaseStashView.clear_rows(parent)


# ==================== 读档 / 地图 ====================
func _load_maps() -> void:
	BaseMapLaunch.load_maps(self)


func _refresh_map_list() -> void:
	BaseMapLaunch.refresh_map_list(self)


func _is_map_unlocked(map: MapData) -> bool:
	return BaseMapLaunch.is_map_unlocked(self, map)


func _on_map_selected(index: int) -> void:
	BaseMapLaunch.on_map_selected(self, index)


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
			if not wd.is_equippable_weapon():
				actions = ["view", "drop"]
			elif wd.is_melee():
				actions = ["equip", "repair", "rename", "view", "drop"]
			else:
				actions = ["equip", "unload", "reload", "change_ammo", "repair", "rename", "view", "drop"]
		elif stack.item is GearData:
			actions = ["equip", "repair", "view", "drop"]
			if stack.is_container():
				actions.insert(1, "open_container")
			if BaseContainerActions.worn_container_stacks(self).size() > 0:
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
	BaseEquipmentActions.context_equip(self, source, index)


func _context_unequip(source: String, index: int) -> void:
	BaseEquipmentActions.context_unequip(self, source, index)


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
		var ws := stack.weapon_state
		var barrel_missing := maxf(AttachmentService.barrel_max_durability(wd, ws) - AttachmentService.barrel_durability(wd, ws), 0.0)
		var action_missing := 0.0
		if wd.action_durability_enabled():
			action_missing = maxf(AttachmentService.action_max_durability(wd, ws) - AttachmentService.action_durability(wd, ws), 0.0)
		if barrel_missing <= 0.0 and action_missing <= 0.0:
			_set_status("%s 耐久已满。" % stack.get_display_name())
			return
		var weapon_cost := int(ceil((barrel_missing + action_missing) * 0.2))
		if GameState.profile.currency < weapon_cost:
			_set_status("修理 %s 需要 ¥%d，资金不足。" % [stack.get_display_name(), weapon_cost])
			return
		GameState.profile.currency -= weapon_cost
		# 装了部件就修部件，否则修原装
		var barrel_part := AttachmentService.barrel_part(ws)
		if barrel_part != null:
			ws.part_durability["barrel"] = barrel_part.part_max_durability
		else:
			ws.current_durability = wd.max_durability
		if wd.action_durability_enabled():
			var action_part := AttachmentService.action_part(ws)
			if action_part != null:
				ws.part_durability["action"] = action_part.part_max_durability
			else:
				ws.action_durability = wd.action_max_durability
		_set_status("已修理 %s（枪管/枪机），花费 ¥%d（耐久上限不变）。" % [stack.get_display_name(), weapon_cost])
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
	BaseEquipmentActions.context_drop(self, source, index)


# ==================== 装备 / 卸下 ====================
func _equip_from_stash(stash_index: int) -> void:
	BaseEquipmentActions.equip_from_stash(self, stash_index)


func _unequip_slot_to_stash(slot_index: int) -> void:
	BaseEquipmentActions.unequip_slot_to_stash(self, slot_index)


# ==================== 拖拽落点 ====================
func _on_weapon_dropped(slot_index: int, data: Dictionary) -> void:
	BaseEquipmentActions.on_weapon_dropped(self, slot_index, data)


func _on_zone_dropped(zone: String, data: Dictionary) -> void:
	BaseEquipmentActions.on_zone_dropped(self, zone, data)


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
	BaseSaveSlots.on_save_pressed(self)


func _on_save_slot(slot: int) -> void:
	BaseSaveSlots.on_save_slot(self, slot)


func _on_load_slot(slot: int) -> void:
	BaseSaveSlots.on_load_slot(self, slot)


# ==================== 回合 / 等待 / 保险 ====================
func _build_task_ui(top_hbox: HBoxContainer) -> void:
	_task_button = Button.new()
	_task_button.text = "任务"
	_task_button.custom_minimum_size = Vector2(62, 36)
	_task_button.pressed.connect(_on_task_pressed)
	top_hbox.add_child(_task_button)
	top_hbox.move_child(_task_button, %MerchantButton.get_index())


func _on_task_pressed() -> void:
	if _task_panel != null:
		_task_panel.open()


func _on_task_data_changed() -> void:
	_dirty = true
	_persist()
	_set_status("任务奖励已领取。")


func _build_turn_ui(top_hbox: HBoxContainer) -> void:
	_turn_label = Label.new()
	_turn_label.name = "TurnLabel"
	_turn_label.add_theme_font_size_override("font_size", 18)
	_turn_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	top_hbox.add_child(_turn_label)
	top_hbox.move_child(_turn_label, %LevelLabel.get_index())

	_wait_button = Button.new()
	_wait_button.text = "等待…"
	_wait_button.custom_minimum_size = Vector2(0, 38)
	_wait_button.pressed.connect(_on_wait_pressed)

	_insurance_button = Button.new()
	_insurance_button.text = "保险…"
	_insurance_button.custom_minimum_size = Vector2(0, 38)
	_insurance_button.pressed.connect(_on_insurance_pressed)

	var right_vbox := $Margin/Layout/MainRow/RightPanel/RightMargin/RightVBox as VBoxContainer
	_effects_label = Label.new()
	_effects_label.add_theme_font_size_override("font_size", 12)
	_effects_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45, 0.95))
	_effects_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effects_label.custom_minimum_size = Vector2(0, 0)
	right_vbox.add_child(_effects_label)
	right_vbox.move_child(_effects_label, %MapInfo.get_index() + 1)

	right_vbox.add_child(_wait_button)
	right_vbox.add_child(_insurance_button)
	right_vbox.move_child(_wait_button, %LaunchButton.get_index())
	right_vbox.move_child(_insurance_button, %LaunchButton.get_index())


func _refresh_turn_ui() -> void:
	if _turn_label != null:
		_turn_label.text = "第 %d 回合" % TurnService.get_turn()
	if _insurance_button != null:
		var quote := TurnService.quote_pending()
		_insurance_button.text = "保险…" if quote <= 0 else "保险 ¥%d" % quote
	if _effects_label != null:
		var summary := TurnService.get_effect_summary()
		_effects_label.text = ("状态：" + summary) if summary != "" else ""
		_effects_label.visible = summary != ""


func _on_wait_pressed() -> void:
	if _turn_panel != null:
		_turn_panel.open_wait()


func _on_insurance_pressed() -> void:
	if _turn_panel != null:
		_turn_panel.open_insurance()


func _on_wait_confirmed(count: int) -> void:
	# 等待会写入理赔物品/资金，先把基地当前背包同步进档案
	_sync_backpack_to_profile()
	var reports := TurnService.wait_turns(count)
	_dirty = false
	_refresh_all()
	if _turn_panel != null:
		_turn_panel.show_report(reports)
	_set_status("已等待 %d 回合，世界推进到第 %d 回合。" % [count, TurnService.get_turn()])


# ==================== 出击 ====================
func _on_launch_pressed() -> void:
	BaseMapLaunch.launch(self)


func _has_equipped_weapon() -> bool:
	return BaseMapLaunch.has_equipped_weapon()


# ==================== 商人 ====================
func _on_facility_selected(id: int) -> void:
	BaseNavigation.on_facility_selected(self, id)


func _on_merchant_pressed() -> void:
	BaseNavigation.on_merchant_pressed(self)


func _on_merchant_changed() -> void:
	BaseNavigation.on_merchant_changed(self)


func _on_merchant_closed() -> void:
	BaseNavigation.on_merchant_closed(self)


# ==================== 设置 / 退出 ====================
func _on_settings_pressed() -> void:
	BaseNavigation.on_settings_pressed(self)


func _on_settings_back() -> void:
	BaseNavigation.on_settings_back(self)


func _on_quit_pressed() -> void:
	BaseNavigation.on_quit_pressed(self)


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
func _context_open_container(source: String, index: int) -> void:
	BaseContainerActions.context_open_container(self, source, index)


func _on_container_item_selected(id: int) -> void:
	BaseContainerActions.on_container_item_selected(self, id)


func _context_store_in_container(source: String, index: int) -> void:
	BaseContainerActions.context_store_in_container(self, source, index)


func _on_store_container_selected(id: int) -> void:
	BaseContainerActions.on_store_container_selected(self, id)