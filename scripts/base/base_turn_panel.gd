class_name BaseTurnPanel
extends CanvasLayer

# 基地的回合面板：等待选择 / 回合报告 / 武器保险。
# 只做 UI；实际回合推进和保费扣除在 TurnService。

var _base: Node
var _root: Control
var _content: VBoxContainer
var _mode: String = "wait"
var _wait_turns: int = 1
var _insurance_status: Label = null


func _init(base: Node) -> void:
	_base = base
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 85


func _ready() -> void:
	_build()
	hide()


func _build() -> void:
	_root = ColorRect.new()
	_root.color = Color(0, 0, 0, 0.72)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	var style := UiSkin.card_style(Color(0.2, 0.32, 0.38, 1.0), 6)
	style.bg_color = Color(0.045, 0.055, 0.075, 0.98)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	margin.add_child(_content)


func _clear() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_insurance_status = null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		hide()
		if _base != null and _base.has_method("_refresh_turn_ui"):
			_base._refresh_turn_ui()
		get_viewport().set_input_as_handled()


func open_wait() -> void:
	_mode = "wait"
	_wait_turns = 1
	show()
	_render_wait()


func open_insurance() -> void:
	_mode = "insurance"
	show()
	_render_insurance()


func show_report(reports: Array) -> void:
	_mode = "report"
	show()
	_clear()
	_content.add_child(_title("回合报告"))
	for report in reports:
		var turn := int(report.get("turn", TurnService.get_turn()))
		_content.add_child(_label("第 %d 回合" % turn, 16, Color(0.86, 0.78, 0.62)))
		for line in report.get("lines", []):
			_content.add_child(_label("· " + str(line), 13, Color(0.85, 0.9, 0.96)))
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(0, 42)
	close.pressed.connect(hide)
	_content.add_child(close)


func _render_wait() -> void:
	_clear()
	_content.add_child(_title("等待"))
	_content.add_child(_label("当前：第 %d 回合" % TurnService.get_turn(), 14, Color(0.8, 0.88, 0.95)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for n in [1, 3, 5]:
		var btn := Button.new()
		btn.text = "%d 回合" % int(n)
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(120, 40)
		btn.button_pressed = int(n) == _wait_turns
		btn.pressed.connect(func() -> void:
			_wait_turns = int(n)
			_render_wait()
		)
		row.add_child(btn)
	_content.add_child(row)

	var preview := TurnService.preview_wait(_wait_turns)
	_content.add_child(_label("预览（第 %d 回合）" % (TurnService.get_turn() + _wait_turns), 14, Color(0.86, 0.78, 0.62)))
	for entry in preview:
		_content.add_child(_label("%s：补给 %.0f → %.0f    警戒 %.0f → %.0f" % [
			str(entry.get("label", "")),
			float(entry.get("supply_before", 0.0)), float(entry.get("supply_after", 0.0)),
			float(entry.get("pressure_before", 0.0)), float(entry.get("pressure_after", 0.0)),
		], 13, Color(0.78, 0.86, 0.95)))
	_content.add_child(_label("等待会让世界推进；医疗/武装的警戒会上升，生活区有巡逻队会缓慢下降。", 12, Color(1, 0.72, 0.5)))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	var confirm := Button.new()
	confirm.text = "确认等待 %d 回合" % _wait_turns
	confirm.custom_minimum_size = Vector2(0, 44)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.pressed.connect(func() -> void:
		var n := _wait_turns
		hide()
		if _base != null and _base.has_method("_on_wait_confirmed"):
			_base._on_wait_confirmed(n)
	)
	buttons.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(120, 44)
	cancel.pressed.connect(hide)
	buttons.add_child(cancel)
	_content.add_child(buttons)


func _render_insurance() -> void:
	_clear()
	_content.add_child(_title("武器保险"))
	_content.add_child(_label("当前资金：¥%d" % int(GameState.profile.currency), 14, Color(0.86, 0.78, 0.62)))

	if GameState.profile == null or GameState.profile.death_drop_mode == 2:
		_content.add_child(_label("当前死亡掉落模式为“不掉落”，保险暂不可用。", 13, Color(1.0, 0.5, 0.42)))
		var close_only := Button.new()
		close_only.text = "关闭"
		close_only.pressed.connect(hide)
		_content.add_child(close_only)
		return

	var entries := TurnService.get_insurable_items()
	if entries.is_empty():
		_content.add_child(_label("没有可投保的武器/穿戴物。", 13, Color(1, 1, 1, 0.6)))
	else:
		var hint_text := "勾选要投保的装备；保费在出击时扣除，撤离不退。"
		if GameState.profile.death_drop_mode == 1:
			hint_text = "当前为“武器/穿戴物保留”，只保背包里会掉落的武器/穿戴物。"
		_content.add_child(_label(hint_text, 12, Color(1, 1, 1, 0.55)))
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(620, 170)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_content.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 4)
		scroll.add_child(list)
		for entry in entries:
			var source := str(entry.get("source", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var check := CheckBox.new()
			check.button_pressed = TurnService.pending_insurance.has(source)
			var slot_label := str(entry.get("slot_label", ""))
			var display_name := str(entry.get("display_name", ""))
			check.text = slot_label if slot_label.contains(display_name) else "%s  ·  %s" % [slot_label, display_name]
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			check.toggled.connect(func(pressed: bool) -> void:
				if pressed:
					if not TurnService.pending_insurance.has(source):
						TurnService.pending_insurance.append(source)
				else:
					TurnService.pending_insurance.erase(source)
				_update_insurance_total()
			)
			row.add_child(check)
			var price := Label.new()
			price.text = "¥%d" % int(entry.get("premium", 0))
			price.custom_minimum_size = Vector2(80, 0)
			price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(price)
			list.add_child(row)

	var total := Label.new()
	total.name = "InsuranceTotal"
	total.add_theme_font_size_override("font_size", 15)
	total.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_content.add_child(total)
	_insurance_status = _label("", 12, Color(1, 0.7, 0.45))
	_content.add_child(_insurance_status)
	_update_insurance_total()

	var claims := TurnService.get_pending_claims()
	if not claims.is_empty():
		_content.add_child(HSeparator.new())
		_content.add_child(_label("待理赔", 14, Color(0.86, 0.78, 0.62)))
		for claim in claims:
			_content.add_child(_label("%s · 第 %d 回合必回" % [
				str(claim.get("item_name", "物品")),
				int(claim.get("return_turn", 0)),
			], 12, Color(0.78, 0.86, 0.95)))

	var close := Button.new()
	close.text = "完成"
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(func() -> void:
		hide()
		if _base != null and _base.has_method("_refresh_turn_ui"):
			_base._refresh_turn_ui()
	)
	_content.add_child(close)


func _update_insurance_total() -> void:
	var total := TurnService.quote_pending()
	var label := _content.get_node_or_null("InsuranceTotal") as Label
	if label != null:
		label.text = "本次保费合计：¥%d" % total
	if _insurance_status != null:
		if total > int(GameState.profile.currency):
			_insurance_status.text = "资金不足：当前 ¥%d，需要 ¥%d。" % [int(GameState.profile.currency), total]
			_insurance_status.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		elif _insurance_status.text == "":
			_insurance_status.add_theme_color_override("font_color", Color(1, 0.7, 0.45))
			_insurance_status.text = "选中的装备会在死亡且掉落时进入理赔。"


func _title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	return label


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(620, 0)
	return label
