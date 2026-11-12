class_name SaveLoadPanel
extends Control

# 可复用的存档栏位面板：基地和暂停菜单都用它。
# 它只负责“显示栏位 + 发信号”，真正的同步/读写由调用方处理。

signal save_requested(slot: int)
signal load_requested(slot: int)
signal new_game_requested(slot: int)
signal closed()

enum Mode { FULL, LOAD, NEW }

const SLOT_COUNT := 3

@onready var _title: Label = %TitleLabel
@onready var _slot_list: VBoxContainer = %SlotList

var _mode: Mode = Mode.FULL


func _ready() -> void:
	hide()
	%BackButton.pressed.connect(close)
	%OpenFolderButton.pressed.connect(_on_open_folder_pressed)


func open(title_text: String, mode: Mode = Mode.FULL) -> void:
	_mode = mode
	_title.text = title_text
	refresh()
	show()


func close() -> void:
	hide()
	closed.emit()


func refresh() -> void:
	for child in _slot_list.get_children():
		_slot_list.remove_child(child)
		child.queue_free()
	for i in range(SLOT_COUNT):
		_slot_list.add_child(_build_row(i))


func _build_row(slot: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var has_save: bool = SaveSystem.has_save(slot)

	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if has_save:
		info.text = "栏位 %d · %s" % [slot + 1, _format_time(SaveSystem.get_save_path(slot))]
		info.add_theme_color_override("font_color", Color(0.62, 0.95, 0.68))
	else:
		info.text = "栏位 %d · 空" % (slot + 1)
		info.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62))
	row.add_child(info)

	var save_btn := Button.new()
	save_btn.text = "保存"
	save_btn.pressed.connect(func(): save_requested.emit(slot))
	var load_btn := Button.new()
	load_btn.text = "读取"
	load_btn.disabled = not has_save
	load_btn.pressed.connect(func(): load_requested.emit(slot))

	if _mode == Mode.FULL:
		row.add_child(save_btn)
		row.add_child(load_btn)
	elif _mode == Mode.LOAD:
		row.add_child(load_btn)
	else:  # NEW
		var new_btn := Button.new()
		new_btn.text = "覆盖并开始" if has_save else "开始新游戏"
		new_btn.pressed.connect(func(): new_game_requested.emit(slot))
		row.add_child(new_btn)
	return row


func _format_time(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var unix_time := FileAccess.get_modified_time(path)
	return Time.get_datetime_string_from_unix_time(unix_time, true)


func _on_open_folder_pressed() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))
