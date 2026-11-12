extends CanvasLayer

# 暂停菜单：只负责 UI 与请求转发。
#   继续        -> EventBus.resume_requested
#   保存/读取    -> 复用 SaveLoadPanel（保存前先 sync_from_world）
#   放弃行动    -> EventBus.abandon_raid_requested（由 RaidSession 回滚并结算）
#   设置/退出    -> EventBus / Settings

@onready var _main_panel: VBoxContainer = %MainPanel
@onready var _save_panel: SaveLoadPanel = %SavePanel
@onready var _settings_menu: CanvasLayer = %SettingsMenu

var _music_panel: MusicPlayerPanel = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")

	%ResumeButton.pressed.connect(_on_resume_pressed)
	%SaveLoadButton.pressed.connect(_on_save_load_pressed)
	%AbandonButton.pressed.connect(_on_abandon_pressed)
	%SettingsButton.pressed.connect(_on_settings_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	_settings_menu.back_pressed.connect(_on_settings_back)
	_save_panel.save_requested.connect(_on_slot_save)
	_save_panel.load_requested.connect(_on_slot_load)
	_save_panel.closed.connect(_on_save_panel_closed)

	_music_panel = MusicPlayerPanel.new()
	add_child(_music_panel)
	var music_button := Button.new()
	music_button.text = "音乐"
	music_button.pressed.connect(_music_panel.open)
	_main_panel.add_child(music_button)
	_main_panel.move_child(music_button, %SettingsButton.get_index())

	hide()


func open() -> void:
	_main_panel.show()
	_save_panel.hide()
	_settings_menu.hide()
	show()
	UiState.push(self)


func close() -> void:
	if _music_panel != null:
		_music_panel.close()
	_main_panel.show()
	_save_panel.hide()
	_settings_menu.hide()
	hide()
	UiState.remove(self)


# ==================== 主菜单按钮 ====================
func _on_resume_pressed() -> void:
	EventBus.resume_requested.emit()


func _on_abandon_pressed() -> void:
	EventBus.abandon_raid_requested.emit()


func _on_quit_pressed() -> void:
	EventBus.quit_requested.emit()


# ==================== 面板切换 ====================
func _on_save_load_pressed() -> void:
	# 保存/读取都是“局内档案”，先把玩家身上的数据同步回 Profile
	GameState.sync_from_world()
	_main_panel.hide()
	_save_panel.open("存档管理 · 局内")


func _on_settings_pressed() -> void:
	_main_panel.hide()
	_settings_menu.show()


func _on_settings_back() -> void:
	_settings_menu.hide()
	_main_panel.show()


# 关闭存档面板后回到暂停主菜单，避免卡在只剩遮罩的界面
func _on_save_panel_closed() -> void:
	_main_panel.show()


# ==================== 存档栏位 ====================
func _on_slot_save(slot: int) -> void:
	if GameState.profile == null:
		return
	GameState.sync_from_world()
	SaveSystem.save(GameState.profile, slot)
	_save_panel.refresh()


func _on_slot_load(slot: int) -> void:
	var p = SaveSystem.load_profile(slot)
	if p == null:
		return
	GameState.profile = p
	print("[系统] 读取存档成功，重新加载当前场景以应用数据")
	UiState.clear()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()
