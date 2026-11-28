class_name TaskPanel
extends CanvasLayer

# 任务二级界面：基地顶栏「任务」和 Tab 背包「任务」共用。
# 数据/进度/领取在 TaskService；本面板只负责显示。

signal data_changed
signal closed

var _list: ItemList = null
var _title: Label = null
var _meta: Label = null
var _description: Label = null
var _objectives: VBoxContainer = null
var _rewards: Label = null
var _claim: Button = null
var _status: Label = null
var _shown: Array[TaskData] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 92
	_build()
	hide()


func open() -> void:
	if GameState.profile == null:
		return
	show()
	_refresh_list()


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
	panel.custom_minimum_size = Vector2(980, 620)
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
	box.add_child(header)
	var title := Label.new()
	title.text = "任务"
	title.add_theme_font_size_override("font_size", 26)
	UiSkin.style_title(title)
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint := Label.new()
	hint.text = "Esc 关闭"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.5)
	header.add_child(hint)
	box.add_child(HSeparator.new())

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	box.add_child(body)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(320, 0)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_selected)
	body.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	UiSkin.style_title(_title)
	right.add_child(_title)
	_meta = Label.new()
	_meta.add_theme_font_size_override("font_size", 12)
	_meta.modulate = Color(1, 1, 1, 0.55)
	right.add_child(_meta)
	_description = Label.new()
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size = Vector2(600, 70)
	right.add_child(_description)
	right.add_child(HSeparator.new())

	var obj_title := Label.new()
	obj_title.text = "目标"
	obj_title.add_theme_font_size_override("font_size", 16)
	obj_title.modulate = Color(0.86, 0.78, 0.62)
	right.add_child(obj_title)
	_objectives = VBoxContainer.new()
	_objectives.add_theme_constant_override("separation", 5)
	right.add_child(_objectives)

	var reward_title := Label.new()
	reward_title.text = "奖励"
	reward_title.add_theme_font_size_override("font_size", 16)
	reward_title.modulate = Color(0.86, 0.78, 0.62)
	right.add_child(reward_title)
	_rewards = Label.new()
	_rewards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rewards.custom_minimum_size = Vector2(600, 42)
	_rewards.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	right.add_child(_rewards)

	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer2)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)
	_claim = Button.new()
	_claim.text = "领取奖励"
	_claim.custom_minimum_size = Vector2(0, 40)
	_claim.pressed.connect(_on_claim)
	right.add_child(_claim)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(0, 36)
	close_btn.pressed.connect(close)
	box.add_child(close_btn)


func _refresh_list() -> void:
	_list.clear()
	_shown.clear()
	var active := TaskService.active_tasks(GameState.profile)
	var completed := TaskService.completed_tasks(GameState.profile)
	for task in active:
		_shown.append(task)
		var done := TaskService.task_complete(GameState.profile, task)
		_list.add_item("%s  %s" % ["●" if done else "○", task.title])
	for task in completed:
		_shown.append(task)
		_list.add_item("✓  %s" % task.title)
	if _shown.is_empty():
		_title.text = "暂无任务"
		_meta.text = ""
		_description.text = "新任务会出现在这里。"
		_rewards.text = ""
		_claim.visible = false
		_clear_objectives()
		return
	var select := 0
	for i in range(_shown.size()):
		if GameState.profile.active_tasks.has(_shown[i].id):
			select = i
			break
	_list.select(select)
	_refresh_detail(select)


func _on_selected(index: int) -> void:
	_refresh_detail(index)


func _refresh_detail(index: int) -> void:
	if index < 0 or index >= _shown.size():
		return
	var task := _shown[index]
	_title.text = task.title
	var active := GameState.profile.active_tasks.has(task.id)
	var complete := TaskService.task_complete(GameState.profile, task)
	_meta.text = "%s · %s" % [task.category, "可领取" if active and complete else ("已完成" if not active else "进行中")]
	_description.text = task.description
	_clear_objectives()
	for i in range(task.objectives.size()):
		var objective := task.objectives[i]
		if objective == null:
			continue
		var have := TaskService.count(GameState.profile, task.id, i)
		var need := maxi(objective.required, 1)
		var line := Label.new()
		line.text = "%s  %s  %d / %d" % ["✓" if have >= need else "·", objective.description, mini(have, need), need]
		line.add_theme_font_size_override("font_size", 14)
		line.add_theme_color_override("font_color", Color(0.55, 0.9, 0.62) if have >= need else Color(0.82, 0.86, 0.92))
		_objectives.add_child(line)
	_rewards.text = _reward_text(task)
	_claim.visible = active and complete
	_claim.disabled = not complete
	_claim.text = "领取奖励" if complete else "进行中"
	_status.text = ""


func _reward_text(task: TaskData) -> String:
	var parts: PackedStringArray = []
	if task.reward_currency != 0:
		parts.append("¥%d" % task.reward_currency)
	for reward in task.reward_items:
		if reward == null or reward.item_id == "":
			continue
		var item := ContentRegistry.get_item(reward.item_id)
		parts.append("%s ×%d" % [item.display_name if item != null else reward.item_id, reward.count])
	if task.reward_affinity_npc != "" and task.reward_affinity != 0:
		parts.append("好感度 +%d（%s）" % [task.reward_affinity, task.reward_affinity_npc])
	return " · ".join(parts) if not parts.is_empty() else "无"


func _clear_objectives() -> void:
	for child in _objectives.get_children():
		_objectives.remove_child(child)
		child.queue_free()


func _on_claim() -> void:
	var index := _list.get_selected_items()
	if index.is_empty():
		return
	var i := int(index[0])
	if i < 0 or i >= _shown.size():
		return
	var task := _shown[i]
	var result := TaskService.claim(GameState.profile, task.id)
	if not bool(result.get("ok", false)):
		_status.text = "目标还没完成。"
		return
	var messages: Array = result.get("messages", [])
	var msg := "已领取：" + " · ".join(messages)
	data_changed.emit()
	_refresh_list()
	_status.text = msg


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
