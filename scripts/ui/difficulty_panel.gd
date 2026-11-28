class_name DifficultyPanel
extends CanvasLayer

# 新存档难度：预设 + 每个选项独立选择。

signal confirmed(settings: DifficultySettings)
signal cancelled()

var _settings := DifficultySettings.new()
var _pickers: Array[OptionButton] = []
var _death_picker: OptionButton = null
var _death_values: Array[int] = [0, 1, 2]
var _death_labels: Array[String] = ["全部掉落（硬核）", "武器/穿戴物保留", "不掉落"]
var _values: Array = [
	[0.7, 1.0, 1.3],
	[0.7, 1.0, 1.3],
	[1.3, 1.0, 0.7],
	[0.0, 1.0, 1.5],
	[0.8, 1.0, 1.5],
]
var _labels: Array[String] = [
	"物资刷新率",
	"敌人瞄准精准度",
	"敌人瞄准时间",
	"改造失败惩罚",
	"永久损失找回成本",
]
var _hints: Array[String] = [
	"越低物资越少",
	"越高敌人越准",
	"越高敌人越慢/越宽容",
	"0 = 不会改造失败",
	"越高找回永久损失越贵",
]


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	build_ui()
	hide()


func open() -> void:
	_settings.apply_preset(DifficultySettings.Preset.NORMAL)
	_refresh()
	show()


func close() -> void:
	hide()


func build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 590)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.075, 0.99)
	style.border_color = Color(0.3, 0.4, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title := Label.new()
	title.text = "新存档 · 难度"
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	var desc := Label.new()
	desc.text = "每个选项独立生效；预设只是快速填值。"
	desc.modulate = Color(1, 1, 1, 0.6)
	box.add_child(desc)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	box.add_child(preset_row)
	for p in [[DifficultySettings.Preset.EASY, "简单"], [DifficultySettings.Preset.NORMAL, "标准"], [DifficultySettings.Preset.HARD, "困难"]]:
		var b := Button.new()
		b.text = p[1]
		b.custom_minimum_size = Vector2(100, 34)
		b.pressed.connect(_on_preset.bind(p[0]))
		preset_row.add_child(b)
	box.add_child(HSeparator.new())

	for i in range(_labels.size()):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var label := Label.new()
		label.text = _labels[i]
		label.custom_minimum_size = Vector2(150, 0)
		row.add_child(label)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.item_selected.connect(_on_option_changed.bind(i))
		row.add_child(picker)
		var hint := Label.new()
		hint.text = _hints[i]
		hint.custom_minimum_size = Vector2(220, 0)
		hint.modulate = Color(1, 1, 1, 0.5)
		hint.add_theme_font_size_override("font_size", 12)
		row.add_child(hint)
		_pickers.append(picker)

	# 死亡掉落：独立难度选项，影响 Profile.death_drop_mode
	var death_row := HBoxContainer.new()
	death_row.add_theme_constant_override("separation", 10)
	box.add_child(death_row)
	var death_label := Label.new()
	death_label.text = "死亡掉落"
	death_label.custom_minimum_size = Vector2(150, 0)
	death_row.add_child(death_label)
	_death_picker = OptionButton.new()
	_death_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in _death_labels:
		_death_picker.add_item(label)
	_death_picker.item_selected.connect(_on_death_drop_changed)
	death_row.add_child(_death_picker)
	var death_hint := Label.new()
	death_hint.text = "阵亡时掉什么；保险只在会掉装备的档生效"
	death_hint.custom_minimum_size = Vector2(220, 0)
	death_hint.modulate = Color(1, 1, 1, 0.5)
	death_hint.add_theme_font_size_override("font_size", 12)
	death_row.add_child(death_hint)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(100, 38)
	cancel.pressed.connect(_on_cancel)
	actions.add_child(cancel)
	var confirm := Button.new()
	confirm.text = "以此难度开始"
	confirm.custom_minimum_size = Vector2(180, 38)
	confirm.pressed.connect(_on_confirm)
	actions.add_child(confirm)


func _on_preset(p: int) -> void:
	_settings.apply_preset(p)
	_refresh()


func _on_option_changed(index: int, selected: int) -> void:
	if index < 0 or index >= _values.size():
		return
	_settings.preset = DifficultySettings.Preset.CUSTOM
	var value: float = float(_values[index][selected])
	match index:
		0: _settings.loot_multiplier = value
		1: _settings.enemy_accuracy_multiplier = value
		2: _settings.enemy_aim_time_multiplier = value
		3: _settings.modification_failure_multiplier = value
		4: _settings.permanent_loss_recovery_multiplier = value


func _on_death_drop_changed(selected: int) -> void:
	if selected < 0 or selected >= _death_values.size():
		return
	_settings.preset = DifficultySettings.Preset.CUSTOM
	_settings.death_drop_mode = _death_values[selected]


func _refresh() -> void:
	var current: Array[float] = [
		_settings.loot_multiplier,
		_settings.enemy_accuracy_multiplier,
		_settings.enemy_aim_time_multiplier,
		_settings.modification_failure_multiplier,
		_settings.permanent_loss_recovery_multiplier,
	]
	for i in range(_pickers.size()):
		var picker := _pickers[i]
		picker.clear()
		var values: Array = _values[i]
		var best := 1
		for j in range(values.size()):
			picker.add_item(_format_value(i, float(values[j])))
			if absf(float(values[j]) - current[i]) < 0.01:
				best = j
		picker.select(best)
	if _death_picker != null:
		_death_picker.select(clampi(_settings.death_drop_mode, 0, _death_values.size() - 1))


func _format_value(index: int, value: float) -> String:
	if index == 2:
		if value > 1.01:
			return "慢（宽容）"
		if value < 0.99:
			return "快（危险）"
		return "标准"
	if index == 3:
		if value <= 0.01:
			return "不会失败"
		return "%.1fx 失败率" % value
	return "%.1fx" % value


func _on_confirm() -> void:
	hide()
	confirmed.emit(_settings.copy())


func _on_cancel() -> void:
	hide()
	cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_on_cancel()
		get_viewport().set_input_as_handled()
