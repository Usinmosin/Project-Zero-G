class_name MusicPlayerPanel
extends CanvasLayer

# 通用音乐播放器：列出 data/music 下所有曲目，显示音乐文件名，点击播放。
# 主菜单 / 基地 / 局内暂停菜单共用；Raid 内注册到 UiState，Esc 可关。

var _list: VBoxContainer
var _now: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	_build_ui()
	hide()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "音乐播放器"
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	_now = Label.new()
	_now.add_theme_font_size_override("font_size", 13)
	_now.modulate = Color(1, 1, 1, 0.7)
	vbox.add_child(_now)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var stop_button := Button.new()
	stop_button.text = "停止播放"
	stop_button.pressed.connect(_on_stop_pressed)
	vbox.add_child(stop_button)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.pressed.connect(close)
	vbox.add_child(close_button)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_rebuild_list()
	_refresh_now()
	show()
	if UiState.is_raid():
		UiState.push(self)


func close() -> void:
	hide()
	UiState.remove(self)


func _rebuild_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	var tracks := MusicManager.get_tracks()
	if tracks.is_empty():
		var empty := Label.new()
		empty.text = "data/music/ 下没有曲目。"
		_list.add_child(empty)
		return

	for track in tracks:
		var button := Button.new()
		var playing_text := "    [播放中]" if MusicManager.is_playing(track.id) else ""
		button.text = MusicManager.track_label(track) + playing_text
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_track_pressed.bind(track.id))
		_list.add_child(button)


func _refresh_now() -> void:
	if MusicManager.current_track_id == "":
		_now.text = "当前：未播放"
		return
	var track := MusicManager.get_track(MusicManager.current_track_id)
	_now.text = "当前：%s" % MusicManager.track_label(track)


func _on_track_pressed(track_id: String) -> void:
	MusicManager.play(track_id)
	_rebuild_list()
	_refresh_now()


func _on_stop_pressed() -> void:
	MusicManager.stop()
	_rebuild_list()
	_refresh_now()
