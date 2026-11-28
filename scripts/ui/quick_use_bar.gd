class_name QuickUseBar
extends Control

# 1-0 快捷物品栏。
# - 左键点击格子使用，数字键 1-0 也能使用
# - 右键格子：绑定背包里的消耗品 / 清除绑定
# - 有图标显示图标，无图标显示名字；显示剩余数量，用完变暗
# - 绑定保存在 Profile.quick_items（10 格，可存档）
# - 显示方式：持续 / 激活后 5 秒 / 隐藏（Settings.quick_bar_mode）

const SLOT_COUNT := 10
const AUTO_REVEAL_SECONDS := 5.0

# 60% 缩放：原来 60x62 / 图标 24 / 面板 652 宽
const SLOT_SIZE := Vector2(38, 44)
const ICON_SIZE := Vector2(14, 14)
const NAME_WIDTH := 36
const PANEL_WIDTH := 200.0

var _slots: Array[Dictionary] = []
var _panel: PanelContainer = null
var _status: Label = null
var _status_timer: float = 0.0
var _bind_menu: PopupMenu = null
var _bind_slot: int = -1
var _flash: Dictionary = {}          # slot index -> 剩余高亮时间
var _style_empty: StyleBoxFlat = null
var _style_item: StyleBoxFlat = null
var _style_weapon: StyleBoxFlat = null
var _style_flash: StyleBoxFlat = null
var _mode: int = Settings.HudMode.ALWAYS
var _reveal_left: float = 0.0


func _ready() -> void:
	add_to_group("quick_use_bar")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_build_bind_menu()
	refresh()
	if not Settings.hud_display_changed.is_connected(_on_hud_display_changed):
		Settings.hud_display_changed.connect(_on_hud_display_changed)
	if not EventBus.item_used.is_connected(_on_item_used):
		EventBus.item_used.connect(_on_item_used)
	_apply_mode()
	call_deferred("_connect_weapon_signals")


func _build_ui() -> void:
	_style_empty = _make_style(Color(0.08, 0.095, 0.12, 0.95), Color(0.2, 0.25, 0.33, 1.0))
	_style_item = _make_style(Color(0.08, 0.1, 0.13, 0.98), Color(0.24, 0.32, 0.42, 1.0))
	_style_weapon = _make_style(Color(0.11, 0.09, 0.06, 0.98), Color(0.72, 0.52, 0.24, 1.0))
	_style_flash = _make_style(Color(0.12, 0.16, 0.2, 0.98), Color(0.45, 0.75, 0.6, 1.0))

	var panel := PanelContainer.new()
	panel.name = "QuickPanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_WIDTH
	panel.offset_right = PANEL_WIDTH
	panel.offset_top = -70.0
	panel.offset_bottom = -6.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.06, 0.82)
	style.border_color = Color(0.25, 0.3, 0.38, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	_panel = panel

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	panel.add_child(root)

	var row := HBoxContainer.new()
	row.name = "Slots"
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(row)

	for i in range(SLOT_COUNT):
		row.add_child(_build_slot(i))

	_status = Label.new()
	_status.name = "QuickStatus"
	_status.add_theme_font_size_override("font_size", 9)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate = Color(0.85, 0.95, 0.9, 0.0)
	root.add_child(_status)


func _build_slot(index: int) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.name = "QuickSlot%d" % ((index + 1) % 10)
	slot.custom_minimum_size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.add_theme_stylebox_override("panel", _style_empty)
	slot.tooltip_text = "快捷键 %d" % ((index + 1) % 10)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(content)

	var key_label := Label.new()
	key_label.text = str((index + 1) % 10)
	key_label.add_theme_font_size_override("font_size", 8)
	key_label.modulate = Color(1, 1, 1, 0.55)
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(key_label)

	var icon := TextureRect.new()
	icon.custom_minimum_size = ICON_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.visible = false
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)

	var name_label := Label.new()
	name_label.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_size_override("font_size", 8)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_label)

	var count_label := Label.new()
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.add_theme_font_size_override("font_size", 8)
	count_label.modulate = Color(0.7, 0.95, 0.8)
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(count_label)

	var hitbox := Button.new()
	hitbox.flat = true
	hitbox.focus_mode = Control.FOCUS_NONE
	hitbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hitbox.mouse_filter = Control.MOUSE_FILTER_STOP
	hitbox.pressed.connect(_on_slot_pressed.bind(index))
	hitbox.gui_input.connect(_on_slot_gui_input.bind(index))
	slot.add_child(hitbox)

	_slots.append({
		"panel": slot,
		"icon": icon,
		"name": name_label,
		"count": count_label,
		"hitbox": hitbox,
	})
	return slot


func _make_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style


func _slot_style(highlight: bool) -> StyleBoxFlat:
	return _style_flash if highlight else _style_empty


func _build_bind_menu() -> void:
	_bind_menu = PopupMenu.new()
	_bind_menu.name = "QuickBindMenu"
	_bind_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bind_menu)
	_bind_menu.id_pressed.connect(_on_bind_selected)


# ==================== 显示方式（持续 / 激活 5 秒 / 隐藏）====================

func _apply_mode() -> void:
	_mode = Settings.quick_bar_mode
	_apply_visibility()


func _apply_visibility() -> void:
	if _panel == null:
		return
	match _mode:
		Settings.HudMode.ALWAYS:
			_panel.visible = true
		Settings.HudMode.HIDDEN:
			_panel.visible = false
			if _bind_menu != null:
				_bind_menu.hide()
		_:
			_panel.visible = _reveal_left > 0.0
			if not _panel.visible and _bind_menu != null:
				_bind_menu.hide()


# “激活”快捷栏：切换武器、使用物品、按数字键时调用；自动模式显示 5 秒
func reveal(duration: float = AUTO_REVEAL_SECONDS) -> void:
	if _mode == Settings.HudMode.HIDDEN:
		return
	if _mode == Settings.HudMode.ALWAYS:
		_apply_visibility()
		return
	_reveal_left = maxf(_reveal_left, duration)
	_apply_visibility()


func _on_hud_display_changed() -> void:
	_mode = Settings.quick_bar_mode
	if _mode != Settings.HudMode.AUTO:
		_reveal_left = 0.0
	_apply_visibility()


func _on_item_used(_item_id: String) -> void:
	reveal()


func _connect_weapon_signals() -> void:
	var wc := get_tree().get_first_node_in_group("weapon_controller")
	if wc != null and wc.has_signal("weapon_changed") and not wc.weapon_changed.is_connected(_on_weapon_changed):
		wc.weapon_changed.connect(_on_weapon_changed)


func _on_weapon_changed(_weapon_name: String) -> void:
	reveal()


# 暂停 / 正在右键绑定 / 鼠标停在快捷栏上时，不急着隐藏
func _reveal_should_freeze() -> bool:
	if get_tree().paused:
		return true
	if _bind_menu != null and _bind_menu.visible:
		return true
	if _panel != null and _panel.visible:
		return _panel.get_global_rect().has_point(get_viewport().get_mouse_position())
	return false


# ==================== 绑定数据 ====================

func _bindings() -> Array:
	if GameState.profile == null:
		return []
	return GameState.profile.quick_items


func _item_id_at(index: int) -> String:
	var bindings := _bindings()
	if index < 0 or index >= bindings.size():
		return ""
	return str(bindings[index])


func _set_binding(index: int, item_id: String) -> void:
	if GameState.profile == null or index < 0 or index >= SLOT_COUNT:
		return
	var arr: Array[String] = []
	arr.assign(GameState.profile.quick_items)
	while arr.size() < SLOT_COUNT:
		arr.append("")
	arr[index] = item_id
	GameState.profile.quick_items = arr
	refresh()
	reveal()


func bind_slot(index: int, item_id: String) -> void:
	_set_binding(index, item_id)


func unbind_slot(index: int) -> void:
	_set_binding(index, "")


func has_binding_for_key(key: int) -> bool:
	var index := (key - 1) % 10 if key > 0 else 9
	return _item_id_at(index) != ""


# ==================== 显示 ====================

func refresh() -> void:
	if _slots.is_empty():
		return
	for i in range(SLOT_COUNT):
		var item_id := _item_id_at(i)
		var slot: Dictionary = _slots[i]
		var item: ItemData = ContentRegistry.get_item(item_id) if item_id != "" else null
		var icon: TextureRect = slot["icon"]
		var name_label: Label = slot["name"]
		var count_label: Label = slot["count"]
		var hitbox: Button = slot["hitbox"]
		var panel: PanelContainer = slot["panel"]
		var flashed := float(_flash.get(i, 0.0)) > 0.0

		if item == null:
			# 没有被快捷物品占用时，显示武器槽位占用的快捷键
			var weapon := _weapon_for_key((i + 1) % 10)
			if weapon != null:
				icon.texture = weapon.icon
				icon.visible = weapon.icon != null
				name_label.text = "" if weapon.icon != null else weapon.display_name
				name_label.modulate = Color(1.0, 0.92, 0.75, 0.95)
				count_label.text = "武器"
				count_label.modulate = Color(0.95, 0.78, 0.45)
				hitbox.tooltip_text = "武器槽位：%s\n按 %d 切换" % [weapon.display_name, (i + 1) % 10]
				panel.add_theme_stylebox_override("panel", _style_weapon)
				continue
			icon.visible = false
			name_label.text = "空"
			name_label.modulate = Color(1, 1, 1, 0.3)
			count_label.text = ""
			hitbox.tooltip_text = "快捷键 %d（空）· 右键绑定" % ((i + 1) % 10)
			panel.add_theme_stylebox_override("panel", _style_flash if flashed else _style_empty)
			continue

		if item.icon != null:
			icon.texture = item.icon
			icon.visible = true
			name_label.text = ""
		else:
			icon.visible = false
			name_label.text = item.display_name
		var count := _inventory_count(item_id)
		name_label.modulate = Color(0.95, 0.98, 1.0, 0.95) if count > 0 else Color(1, 1, 1, 0.35)
		count_label.text = "×%d" % count if count > 0 else "无"
		count_label.modulate = Color(0.7, 0.95, 0.8) if count > 0 else Color(1.0, 0.5, 0.45)
		hitbox.tooltip_text = "%s ×%d\n快捷键 %d · 右键重新绑定" % [item.display_name, count, (i + 1) % 10]
		panel.add_theme_stylebox_override("panel", _style_flash if flashed else _style_item)


# 该快捷键上装备的武器（1-0 对应 WeaponController 的槽位热键）
func _weapon_for_key(key: int) -> WeaponData:
	var wc := get_tree().get_first_node_in_group("weapon_controller")
	if wc == null or not wc.has_method("get_slot_hotkey"):
		return null
	for i in range(wc._slots.size()):
		if int(wc.get_slot_hotkey(i)) != key:
			continue
		var stack = wc._slots[i]
		if stack != null and stack.item is WeaponData:
			return stack.item as WeaponData
	return null


func _inventory_count(item_id: String) -> int:
	if item_id == "":
		return 0
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return 0
	var total := 0
	for stack in player.inventory.items:
		if stack != null and stack.item != null and stack.item.id == item_id:
			total += stack.count
	return total


# ==================== 交互 ====================

func _on_slot_pressed(index: int) -> void:
	use_slot(index)


func _on_slot_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_open_bind_menu(index)
			get_viewport().set_input_as_handled()


func _open_bind_menu(index: int) -> void:
	if _bind_menu == null:
		return
	reveal()
	_bind_slot = index
	_bind_menu.clear()
	var player := get_tree().get_first_node_in_group("player")
	var seen := {}
	if player != null and player.inventory != null:
		for stack in player.inventory.items:
			if stack == null or not (stack.item is ConsumableData or stack.item is ThrowableData):
				continue
			if seen.has(stack.item.id):
				continue
			seen[stack.item.id] = true
			_bind_menu.add_item("%s ×%d" % [stack.item.display_name, _inventory_count(stack.item.id)])
			_bind_menu.set_item_metadata(_bind_menu.item_count - 1, stack.item.id)
	if _bind_menu.item_count == 0:
		_bind_menu.add_item("（背包里没有消耗品/投掷物）")
		_bind_menu.set_item_disabled(0, true)
	if _item_id_at(index) != "":
		_bind_menu.add_separator()
		_bind_menu.add_item("清除绑定")
		_bind_menu.set_item_metadata(_bind_menu.item_count - 1, "")
	_bind_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i(220, 12 * 28)))


func _on_bind_selected(id: int) -> void:
	var item_id := str(_bind_menu.get_item_metadata(id))
	if item_id == "" and _item_id_at(_bind_slot) == "":
		return
	_set_binding(_bind_slot, item_id)
	_show_status("已绑定 %s 到快捷键 %d" % [
		ContentRegistry.get_item(item_id).display_name if item_id != "" else "空",
		(_bind_slot + 1) % 10,
	] if item_id != "" else "已清除快捷键 %d" % ((_bind_slot + 1) % 10))


# ==================== 使用 ====================

func use_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	if get_tree().paused:
		return
	reveal()
	var item_id := _item_id_at(index)
	if item_id == "":
		_show_status("快捷键 %d 未绑定" % ((index + 1) % 10))
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return
	var stack: ItemStack = null
	for s in player.inventory.items:
		if s != null and s.item != null and s.item.id == item_id:
			stack = s
			break
	if stack == null:
		_show_status("快捷栏物品已用完")
		refresh()
		return
	var message := ""
	if stack.item is ThrowableData:
		var hand = player.get_node_or_null("ThrowableHandController")
		if hand != null and hand.has_method("toggle_hold"):
			message = hand.toggle_hold(stack)
		else:
			# 兼容没有手持控制器的测试场景/旧地图。
			message = ThrowableService.throw_from(player, stack)
	else:
		message = ConsumableUseService.use(player, stack)
	if message == "":
		return
	_flash[index] = 0.35
	_show_status(message)
	GameLog.add("[快捷] " + message)
	refresh()


func _show_status(text: String) -> void:
	if _status == null:
		return
	_status.text = text
	_status.modulate = Color(0.85, 0.95, 0.9, 0.95)
	_status_timer = 2.6


func _process(delta: float) -> void:
	if _mode == Settings.HudMode.AUTO and _reveal_left > 0.0 and not _reveal_should_freeze():
		_reveal_left = maxf(_reveal_left - delta, 0.0)
		if _reveal_left <= 0.0:
			_apply_visibility()
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0:
			_status.modulate = Color(0.85, 0.95, 0.9, 0.0)
	var dirty := false
	for key in _flash.keys():
		_flash[key] = float(_flash[key]) - delta
		if float(_flash[key]) <= 0.0:
			_flash.erase(key)
			dirty = true
	if dirty:
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var index := -1
	if key >= KEY_1 and key <= KEY_9:
		index = key - KEY_1
	elif key == KEY_0:
		index = 9
	if index < 0:
		return
	reveal()
	if _item_id_at(index) != "":
		use_slot(index)
		get_viewport().set_input_as_handled()
