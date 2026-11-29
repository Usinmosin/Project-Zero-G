extends Control

# 主菜单：开始游戏 -> 二级页面（新游戏 / 继续游戏 / 载入游戏）。
# 新游戏可以选择存档栏位；已有存档会弹确认覆盖。
# 进入基地后由基地负责 BGM 切换。

@onready var _save_panel: SaveLoadPanel = %SavePanel
@onready var _settings_menu: CanvasLayer = %SettingsMenu
@onready var _game_submenu: VBoxContainer = %GameSubmenu
@onready var _hint: Label = $Center/Panel/Margin/VBox/Hint

var _music_panel: MusicPlayerPanel = null
var _mod_panel: ModPanel = null
var _difficulty_panel: DifficultyPanel = null
var _main_buttons: Array[Button] = []
var _confirm: ConfirmationDialog = null
var _pending_slot: int = -1


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	MusicManager.play("menu")
	ItemUI.close_all()
	UiState.clear()

	_music_panel = MusicPlayerPanel.new()
	add_child(_music_panel)
	_difficulty_panel = DifficultyPanel.new()
	add_child(_difficulty_panel)
	_difficulty_panel.confirmed.connect(_on_difficulty_confirmed)

	%StartButton.pressed.connect(_on_start_pressed)
	%SettingsButton.pressed.connect(_on_settings_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	%BackButton.pressed.connect(_show_main_page)
	%NewGameButton.pressed.connect(_on_new_game_pressed)
	%ContinueButton.pressed.connect(_on_continue_pressed)
	%LoadGameButton.pressed.connect(_on_load_pressed)

	var vbox := %SettingsButton.get_parent()
	var music_button := Button.new()
	music_button.text = "音乐"
	music_button.pressed.connect(_music_panel.open)
	vbox.add_child(music_button)
	vbox.move_child(music_button, %SettingsButton.get_index())

	_mod_panel = ModPanel.new()
	add_child(_mod_panel)
	var mod_button := Button.new()
	mod_button.text = "Mod 管理"
	mod_button.pressed.connect(_mod_panel.open)
	vbox.add_child(mod_button)
	vbox.move_child(mod_button, %SettingsButton.get_index())

	_main_buttons = [%StartButton, %SettingsButton, %QuitButton, music_button, mod_button]
	%StartButton.visible = true
	%SettingsButton.visible = true
	%QuitButton.visible = true
	%LoadButton.visible = false
	_game_submenu.visible = false

	_confirm = ConfirmationDialog.new()
	_confirm.title = "覆盖存档"
	_confirm.ok_button_text = "覆盖并开始"
	_confirm.cancel_button_text = "取消"
	_confirm.confirmed.connect(_on_confirm_overwrite)
	add_child(_confirm)

	_save_panel.load_requested.connect(_on_load_slot)
	_save_panel.new_game_requested.connect(_on_new_game_requested)
	_save_panel.save_requested.connect(_on_save_slot)
	_settings_menu.back_pressed.connect(_on_settings_back)

	_refresh_continue_button()
	_hint.text = "开始游戏后选择新游戏 / 继续游戏 / 载入游戏"
	_apply_skin()


# 用 CC0 星空背景 + 石材面板美化主菜单
func _apply_skin() -> void:
	var bg := UiSkin.add_background(self, UiSkin.MENU_BG, 0.85)
	var overlay := get_node_or_null("Background") as ColorRect
	UiSkin.fade_color_rect(overlay, 0.45)
	var accent := get_node_or_null("Accent") as ColorRect
	if accent != null:
		accent.color = Color(0.05, 0.09, 0.14, 0.35)
	var panel := get_node_or_null("Center/Panel") as PanelContainer
	UiSkin.style_panel(panel, Color(0.2, 0.24, 0.31))

	# 标题：白字 + 暖色辉光，分隔线改成强调色
	var title := get_node_or_null("Center/Panel/Margin/VBox/Title") as Label
	if title != null:
		title.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
		title.add_theme_color_override("font_shadow_color", Color(0.85, 0.62, 0.25, 0.55))
		title.add_theme_constant_override("shadow_offset_y", 3)
		title.add_theme_constant_override("shadow_outline_size", 10)
	var separator := get_node_or_null("Center/Panel/Margin/VBox/HSeparator") as HSeparator
	if separator != null:
		var line := StyleBoxLine.new()
		line.color = Color(0.85, 0.62, 0.25, 0.55)
		line.thickness = 2
		separator.add_theme_stylebox_override("separator", line)

	# 背景缓慢推镜，让静态星空有呼吸感
	if bg != null:
		bg.pivot_offset = get_viewport().get_visible_rect().size * 0.5
		var tween := create_tween().set_loops()
		tween.tween_property(bg, "scale", Vector2(1.05, 1.05), 26.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(bg, "scale", Vector2.ONE, 26.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_start_pressed() -> void:
	_show_game_page()


func _show_game_page() -> void:
	for button in _main_buttons:
		button.visible = false
	_game_submenu.visible = true
	_refresh_continue_button()
	_hint.text = "新游戏会覆盖所选栏位；继续游戏读取最近保存的栏位。"


func _show_main_page() -> void:
	_game_submenu.visible = false
	for button in _main_buttons:
		button.visible = true
	_hint.text = "开始游戏后选择新游戏 / 继续游戏 / 载入游戏"


func _refresh_continue_button() -> void:
	var slot := _latest_save_slot()
	%ContinueButton.disabled = slot < 0
	%ContinueButton.text = "继续游戏" if slot >= 0 else "继续游戏（无存档）"


func _latest_save_slot() -> int:
	var best_slot := -1
	var best_time := -1
	for slot in range(SaveLoadPanel.SLOT_COUNT):
		if not SaveSystem.has_save(slot):
			continue
		var t := FileAccess.get_modified_time(SaveSystem.get_save_path(slot))
		if t > best_time:
			best_time = t
			best_slot = slot
	return best_slot


func _on_continue_pressed() -> void:
	var slot := _latest_save_slot()
	if slot < 0:
		_hint.text = "没有可继续的存档，请选择新游戏。"
		return
	var profile: Profile = SaveSystem.load_profile(slot)
	if profile == null:
		_hint.text = "读取存档失败。"
		return
	GameState.profile = profile
	GameState.active_save_slot = slot
	_enter_base()


func _on_new_game_pressed() -> void:
	_save_panel.open("新游戏 · 选择存档栏位", SaveLoadPanel.Mode.NEW)


func _on_new_game_requested(slot: int) -> void:
	if SaveSystem.has_save(slot):
		_pending_slot = slot
		_confirm.dialog_text = "栏位 %d 已有存档，新游戏会覆盖它。\n确定要覆盖并开始吗？" % (slot + 1)
		_confirm.popup_centered()
		return
	_open_difficulty(slot)


func _on_confirm_overwrite() -> void:
	if _pending_slot < 0:
		return
	var slot := _pending_slot
	_pending_slot = -1
	_open_difficulty(slot)


func _open_difficulty(slot: int) -> void:
	_pending_slot = slot
	_difficulty_panel.open()


func _on_difficulty_confirmed(settings: DifficultySettings) -> void:
	var slot := _pending_slot
	_pending_slot = -1
	if slot < 0:
		return
	_start_new_game(slot, settings)


func _start_new_game(slot: int, difficulty: DifficultySettings = null) -> void:
	GameState.create_new_profile(slot, difficulty)
	_enter_base()


func _on_load_pressed() -> void:
	_save_panel.open("载入游戏", SaveLoadPanel.Mode.LOAD)


func _on_load_slot(slot: int) -> void:
	var profile: Profile = SaveSystem.load_profile(slot)
	if profile == null:
		return
	GameState.profile = profile
	GameState.active_save_slot = slot
	_save_panel.close()
	_enter_base()


func _on_save_slot(slot: int) -> void:
	if GameState.profile == null:
		return
	SaveSystem.save(GameState.profile, slot)
	_save_panel.refresh()


func _on_settings_pressed() -> void:
	_settings_menu.show()


func _on_settings_back() -> void:
	_settings_menu.hide()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _enter_base() -> void:
	SceneManager.change_scene("res://scenes/base.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _music_panel != null and _music_panel.visible:
		return
	if _save_panel.visible:
		_save_panel.close()
		get_viewport().set_input_as_handled()
	elif _settings_menu.visible:
		_settings_menu.hide()
		get_viewport().set_input_as_handled()
	elif _game_submenu.visible:
		_show_main_page()
		get_viewport().set_input_as_handled()
