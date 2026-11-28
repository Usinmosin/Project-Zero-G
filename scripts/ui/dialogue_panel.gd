class_name DialoguePanel
extends CanvasLayer

# 商人对话窗口：显示 NPC 立绘/好感度/文本/选项；逻辑全在 DialogueService。

signal data_changed
signal closed

var _npc: NpcData = null
var _data: DialogueData = null
var _current_node: DialogueNodeData = null
var _portrait: TextureRect = null
var _name_label: Label = null
var _title_label: Label = null
var _affinity_bar: ProgressBar = null
var _affinity_label: Label = null
var _text_label: Label = null
var _choices: VBoxContainer = null
var _status: Label = null
var _talk_reported: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	_build()
	hide()


func open(npc: NpcData) -> bool:
	if npc == null:
		return false
	_data = DialogueService.load_for_npc(npc.id)
	if _data == null:
		return false
	_npc = npc
	_talk_reported = false
	_show_node(DialogueService.start_node(_data))
	show()
	return true


func close() -> void:
	hide()
	closed.emit()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 600)
	var style := UiSkin.card_style(Color(0.25, 0.4, 0.45, 1.0), 6)
	style.bg_color = Color(0.045, 0.055, 0.075, 0.99)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	box.add_child(header)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(112, 112)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(_portrait)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 24)
	UiSkin.style_title(_name_label)
	info.add_child(_name_label)
	_title_label = Label.new()
	_title_label.modulate = Color(1, 1, 1, 0.65)
	info.add_child(_title_label)
	_affinity_bar = ProgressBar.new()
	_affinity_bar.custom_minimum_size = Vector2(0, 14)
	info.add_child(_affinity_bar)
	_affinity_label = Label.new()
	_affinity_label.add_theme_font_size_override("font_size", 12)
	_affinity_label.modulate = Color(1, 1, 1, 0.6)
	info.add_child(_affinity_label)

	box.add_child(HSeparator.new())
	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(700, 110)
	_text_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_text_label)
	box.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", 6)
	scroll.add_child(_choices)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var close_btn := Button.new()
	close_btn.text = "结束对话"
	close_btn.custom_minimum_size = Vector2(0, 38)
	close_btn.pressed.connect(close)
	box.add_child(close_btn)


func _show_node(node_id: String) -> void:
	if _data == null:
		close()
		return
	var node := DialogueService.node(_data, node_id)
	if node == null:
		close()
		return
	_current_node = node
	_text_label.text = node.text
	_refresh_header()

	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()

	var entries := DialogueService.choices_for(_data, node, GameState.profile)
	if entries.is_empty():
		var btn := Button.new()
		if node.next_id != "":
			btn.text = "继续"
			btn.pressed.connect(func() -> void: _show_node(node.next_id))
		else:
			btn.text = "结束对话"
			btn.pressed.connect(close)
		btn.custom_minimum_size = Vector2(0, 38)
		_choices.add_child(btn)
		return

	for entry in entries:
		var choice: DialogueChoiceData = entry.get("choice")
		if choice == null:
			continue
		var btn := Button.new()
		var hint := str(entry.get("hint", ""))
		btn.text = choice.text if hint == "" else "%s（%s）" % [choice.text, hint]
		btn.disabled = not bool(entry.get("available", false))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_on_choice.bind(choice))
		_choices.add_child(btn)


func _on_choice(choice: DialogueChoiceData) -> void:
	var result := DialogueService.apply_choice(_data, choice, GameState.profile)
	var messages: Array = result.get("messages", [])
	_status.text = " · ".join(messages)
	if not _talk_reported and _npc != null:
		_talk_reported = true
		TaskService.on_event("talk", _npc.id, 1, GameState.profile)
	_refresh_header()
	data_changed.emit()
	var next_id := str(result.get("next_id", ""))
	if next_id == "":
		close()
	else:
		_show_node(next_id)


func _refresh_header() -> void:
	if _npc == null:
		return
	_portrait.texture = _npc.portrait
	_name_label.text = _npc.display_name
	_title_label.text = _npc.title
	var affinity := GameState.get_npc_affinity(_npc.id)
	_affinity_bar.max_value = float(_npc.max_affinity)
	_affinity_bar.value = float(affinity)
	_affinity_label.text = "好感度 %d / %d" % [affinity, _npc.max_affinity]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
