extends CanvasLayer

signal back_pressed()

# 设置菜单：只负责 UI 交互，实际存储和应用交给 Settings Autoload。
# 包含音量/灵敏度/全屏、瞄准方式、按键自定义、快捷栏与健康 UI 显示方式。
# 每次打开时从 Settings 重新拉取数值，避免别处改动后显示不同步。

@onready var _master_slider: HSlider = $Dim/Center/Panel/Margin/VBox/MasterRow/MasterSlider
@onready var _sfx_slider: HSlider = $Dim/Center/Panel/Margin/VBox/SFXRow/SFXSlider
@onready var _music_slider: HSlider = $Dim/Center/Panel/Margin/VBox/MusicRow/MusicSlider
@onready var _sens_slider: HSlider = $Dim/Center/Panel/Margin/VBox/SensRow/SensSlider
@onready var _full_check: CheckBox = $Dim/Center/Panel/Margin/VBox/FullRow/FullCheck
@onready var _back_button: Button = $Dim/Center/Panel/Margin/VBox/BackButton

@onready var _master_value: Label = $Dim/Center/Panel/Margin/VBox/MasterRow/MasterValue
@onready var _sfx_value: Label = $Dim/Center/Panel/Margin/VBox/SFXRow/SFXValue
@onready var _music_value: Label = $Dim/Center/Panel/Margin/VBox/MusicRow/MusicValue
@onready var _sens_value: Label = $Dim/Center/Panel/Margin/VBox/SensRow/SensValue

var _hole_max_slider: HSlider = null
var _hole_life_slider: HSlider = null
var _hole_max_value: Label = null
var _hole_life_value: Label = null
var _level_music_check: CheckBox = null
var _aim_option: OptionButton = null
var _quick_bar_option: OptionButton = null
var _health_hud_option: OptionButton = null
var _keybind_button: Button = null
var _keybind_panel: Control = null
var _bind_buttons: Dictionary = {}
var _capturing_action: String = ""
var _capturing_button: Button = null

const QUICK_BAR_MODE_LABELS := ["持续显示", "激活时显示 5 秒", "始终隐藏"]
const HEALTH_HUD_MODE_LABELS := ["持续显示", "受伤时显示", "始终隐藏"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	_master_slider.value_changed.connect(_on_master_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sens_slider.value_changed.connect(_on_sens_changed)
	_full_check.toggled.connect(_on_fullscreen_toggled)
	_back_button.pressed.connect(_on_back_pressed)
	visibility_changed.connect(_on_visibility_changed)

	var vbox := $Dim/Center/Panel/Margin/VBox
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "关卡音乐"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_level_music_check = CheckBox.new()
	_level_music_check.text = "进入关卡时切换"
	_level_music_check.toggled.connect(_on_level_music_toggled)
	row.add_child(_level_music_check)
	vbox.add_child(row)
	var hint := vbox.get_node_or_null("Hint")
	if hint != null:
		vbox.move_child(row, hint.get_index())

	UiSkin.style_title(get_node_or_null("Dim/Center/Panel/Margin/VBox/Title") as Label)
	_build_aim_mode_row()
	_build_keybind_entry_row()
	_build_hud_display_rows()
	_build_bullet_hole_rows()
	_build_keybind_panel()
	_refresh_keybind_buttons()

	_refresh_values()


func _on_visibility_changed() -> void:
	if visible:
		_refresh_values()
		_refresh_keybind_buttons()
		_refresh_aim_option()
		_refresh_hud_options()
	else:
		_cancel_capture()
		if _keybind_panel != null:
			_keybind_panel.visible = false


# 从 Settings 拉取当前值（不触发 value_changed，避免打开面板就写盘）
func _refresh_values() -> void:
	_master_slider.set_value_no_signal(Settings.master_volume)
	_sfx_slider.set_value_no_signal(Settings.sfx_volume)
	_music_slider.set_value_no_signal(Settings.music_volume)
	_sens_slider.set_value_no_signal(Settings.sensitivity_multiplier)
	_full_check.set_pressed_no_signal(Settings.fullscreen)
	if _level_music_check != null:
		_level_music_check.set_pressed_no_signal(Settings.level_music_enabled)
	_refresh_aim_option()
	_refresh_hud_options()
	_refresh_bullet_hole_options()
	_update_value_labels()


func _update_value_labels() -> void:
	_master_value.text = "%d%%" % roundi(_master_slider.value * 100.0)
	_sfx_value.text = "%d%%" % roundi(_sfx_slider.value * 100.0)
	_music_value.text = "%d%%" % roundi(_music_slider.value * 100.0)
	_sens_value.text = "%.2fx" % _sens_slider.value
	if _hole_max_value != null:
		_hole_max_value.text = "%d 个" % roundi(_hole_max_slider.value)
	if _hole_life_value != null:
		_hole_life_value.text = "%d 秒" % roundi(_hole_life_slider.value)


func _on_master_changed(value: float) -> void:
	Settings.set_master_volume(value)
	_update_value_labels()


func _on_sfx_changed(value: float) -> void:
	Settings.set_sfx_volume(value)
	_update_value_labels()


func _on_music_changed(value: float) -> void:
	Settings.set_music_volume(value)
	_update_value_labels()


func _on_sens_changed(value: float) -> void:
	Settings.set_sensitivity_multiplier(value)
	_update_value_labels()


func _on_fullscreen_toggled(enabled: bool) -> void:
	Settings.set_fullscreen(enabled)


func _on_level_music_toggled(enabled: bool) -> void:
	Settings.set_level_music_enabled(enabled)


func _on_back_pressed() -> void:
	back_pressed.emit()


# ==================== 瞄准方式 / 按键自定义 ====================

func _build_aim_mode_row() -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "瞄准方式"
	label.custom_minimum_size = Vector2(120, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_aim_option = OptionButton.new()
	_aim_option.add_item("按住右键", Settings.AimMode.HOLD)
	_aim_option.add_item("右键切换", Settings.AimMode.TOGGLE)
	_aim_option.item_selected.connect(_on_aim_mode_selected)
	row.add_child(_aim_option)
	_insert_before_hint(row)


func _on_aim_mode_selected(index: int) -> void:
	Settings.set_aim_mode(index)
	_refresh_aim_option()


func _refresh_aim_option() -> void:
	if _aim_option != null:
		_aim_option.select(Settings.aim_mode)


# ==================== 快捷栏 / 健康 UI 显示方式 ====================

func _build_hud_display_rows() -> void:
	_quick_bar_option = _build_option_row("快捷栏显示", QUICK_BAR_MODE_LABELS, Settings.quick_bar_mode, _on_quick_bar_mode_selected)
	_health_hud_option = _build_option_row("健康 UI 显示", HEALTH_HUD_MODE_LABELS, Settings.health_hud_mode, _on_health_hud_mode_selected)


func _build_bullet_hole_rows() -> void:
	var max_row := _build_slider_row("弹孔数量上限", 32, 2048, 32, float(Settings.max_bullet_holes), _on_hole_max_changed)
	_hole_max_slider = max_row["slider"]
	_hole_max_value = max_row["value_label"]
	var life_row := _build_slider_row("弹孔存在时长", 5, 180, 5, Settings.bullet_hole_lifetime, _on_hole_life_changed)
	_hole_life_slider = life_row["slider"]
	_hole_life_value = life_row["value_label"]


func _build_slider_row(label_text: String, min_value: float, max_value: float, step: float, value: float, callback: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(140, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(220, 0)
	slider.value_changed.connect(callback)
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(70, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_insert_before_hint(row)
	return {"slider": slider, "value_label": value_label}


func _refresh_bullet_hole_options() -> void:
	if _hole_max_slider == null:
		return
	_hole_max_slider.set_value_no_signal(clampi(Settings.max_bullet_holes, 32, 2048))
	_hole_life_slider.set_value_no_signal(clampf(Settings.bullet_hole_lifetime, 5.0, 180.0))
	_update_value_labels()


func _on_hole_max_changed(value: float) -> void:
	Settings.set_max_bullet_holes(roundi(value))
	_update_value_labels()


func _on_hole_life_changed(value: float) -> void:
	Settings.set_bullet_hole_lifetime(value)
	_update_value_labels()


func _build_option_row(label_text: String, labels: Array, selected: int, callback: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(120, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(220, 0)
	for i in range(labels.size()):
		option.add_item(str(labels[i]), i)
	option.select(clampi(selected, 0, labels.size() - 1))
	option.item_selected.connect(callback)
	row.add_child(option)
	_insert_before_hint(row)
	return option


func _on_quick_bar_mode_selected(index: int) -> void:
	Settings.set_quick_bar_mode(index)
	_refresh_hud_options()


func _on_health_hud_mode_selected(index: int) -> void:
	Settings.set_health_hud_mode(index)
	_refresh_hud_options()


func _refresh_hud_options() -> void:
	if _quick_bar_option != null:
		_quick_bar_option.select(clampi(Settings.quick_bar_mode, 0, QUICK_BAR_MODE_LABELS.size() - 1))
	if _health_hud_option != null:
		_health_hud_option.select(clampi(Settings.health_hud_mode, 0, HEALTH_HUD_MODE_LABELS.size() - 1))


func _build_keybind_entry_row() -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "按键"
	label.custom_minimum_size = Vector2(120, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_keybind_button = Button.new()
	_keybind_button.text = "修改按键…"
	_keybind_button.custom_minimum_size = Vector2(180, 34)
	_keybind_button.pressed.connect(_open_keybinds)
	row.add_child(_keybind_button)
	_insert_before_hint(row)


func _insert_before_hint(node: Control) -> void:
	var vbox := $Dim/Center/Panel/Margin/VBox
	var hint := vbox.get_node_or_null("Hint")
	vbox.add_child(node)
	if hint != null:
		vbox.move_child(node, hint.get_index())


# 按键设置面板（动态生成，盖在设置面板上）
func _build_keybind_panel() -> void:
	var root := ColorRect.new()
	root.name = "KeybindPanelRoot"
	root.color = Color(0, 0, 0, 0.8)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.065, 0.085, 1)
	style.border_color = Color(0.2, 0.24, 0.3, 1)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "按键设置"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "点一个按键，再按新键；Esc 取消。撞键会自动交换。"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	for entry in Settings.BINDABLE_ACTIONS:
		var action: String = entry["id"]
		var label := Label.new()
		label.text = entry["label"]
		label.custom_minimum_size = Vector2(200, 0)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(label)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(300, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_begin_capture.bind(action, btn))
		grid.add_child(btn)
		_bind_buttons[action] = btn

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)
	var reset := Button.new()
	reset.text = "恢复默认按键"
	reset.custom_minimum_size = Vector2(0, 42)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(_on_reset_keybinds)
	buttons.add_child(reset)
	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(0, 42)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close_keybinds)
	buttons.add_child(back)

	_keybind_panel = root


func _open_keybinds() -> void:
	if _keybind_panel == null:
		return
	_refresh_keybind_buttons()
	_refresh_aim_option()
	_keybind_panel.visible = true


func _close_keybinds() -> void:
	_cancel_capture()
	if _keybind_panel != null:
		_keybind_panel.visible = false


func _on_reset_keybinds() -> void:
	Settings.reset_keybindings()
	_refresh_keybind_buttons()


func _begin_capture(action: String, btn: Button) -> void:
	_cancel_capture()
	_capturing_action = action
	_capturing_button = btn
	btn.text = "按新按键…（Esc 取消）"
	btn.modulate = Color(1.0, 0.85, 0.4)


func _cancel_capture() -> void:
	if _capturing_action == "":
		return
	var action := _capturing_action
	_capturing_action = ""
	_capturing_button = null
	_refresh_bind_button(action)


func _refresh_bind_button(action: String) -> void:
	if not _bind_buttons.has(action):
		return
	var btn: Button = _bind_buttons[action]
	if btn != null and is_instance_valid(btn):
		btn.text = Settings.get_action_binding_text(action)
		btn.modulate = Color.WHITE


func _refresh_keybind_buttons() -> void:
	for action in _bind_buttons.keys():
		_refresh_bind_button(str(action))


# 捕获新按键：任意键 / 鼠标按键；Esc 取消
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _capturing_action == "":
		if _keybind_panel != null and _keybind_panel.visible and event.is_action_pressed("ui_cancel"):
			_close_keybinds()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE:
			_cancel_capture()
			get_viewport().set_input_as_handled()
			return
		Settings.set_action_binding(_capturing_action, key)
		_capturing_action = ""
		_capturing_button = null
		_refresh_keybind_buttons()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			Settings.set_action_binding(_capturing_action, mb)
			_capturing_action = ""
			_capturing_button = null
			_refresh_keybind_buttons()
			get_viewport().set_input_as_handled()
