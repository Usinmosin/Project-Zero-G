extends CanvasLayer

signal back_pressed()

# 设置菜单：只负责 UI 交互，实际存储和应用交给 Settings Autoload。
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

var _level_music_check: CheckBox = null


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

	_refresh_values()


func _on_visibility_changed() -> void:
	if visible:
		_refresh_values()


# 从 Settings 拉取当前值（不触发 value_changed，避免打开面板就写盘）
func _refresh_values() -> void:
	_master_slider.set_value_no_signal(Settings.master_volume)
	_sfx_slider.set_value_no_signal(Settings.sfx_volume)
	_music_slider.set_value_no_signal(Settings.music_volume)
	_sens_slider.set_value_no_signal(Settings.sensitivity_multiplier)
	_full_check.set_pressed_no_signal(Settings.fullscreen)
	if _level_music_check != null:
		_level_music_check.set_pressed_no_signal(Settings.level_music_enabled)
	_update_value_labels()


func _update_value_labels() -> void:
	_master_value.text = "%d%%" % roundi(_master_slider.value * 100.0)
	_sfx_value.text = "%d%%" % roundi(_sfx_slider.value * 100.0)
	_music_value.text = "%d%%" % roundi(_music_slider.value * 100.0)
	_sens_value.text = "%.2fx" % _sens_slider.value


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
