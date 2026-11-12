extends Node

var developer_mode: bool = false

# Settings 全局单例：管理音量、灵敏度、全屏，并持久化到 user://settings.cfg

# 鼠标灵敏度变化时通知订阅方（主要是 player.gd）
signal mouse_sensitivity_changed(value: float)

# 灵敏度基础值，最终值 = 基础值 × 倍数
const BASE_SENSITIVITY := 0.002
const CONFIG_PATH := "user://settings.cfg"

# 当前设置
var master_volume: float = 1.0
var sfx_volume: float = 1.0
var music_volume: float = 0.7
var sensitivity_multiplier: float = 1.0
var fullscreen: bool = false
var level_music_enabled: bool = true   # 进入关卡时切换关卡音乐（默认开）

# 内部：ConfigFile 实例，只用于读写
var _config := ConfigFile.new()


func _ready() -> void:
	# 启动时先加载已保存的设置并应用
	_load()
	_apply_all()


# ==================== 读写文件 ====================

func _load() -> void:
	# 文件不存在时返回错误码，直接跳过，使用默认值
	if _config.load(CONFIG_PATH) != OK:
		return
	master_volume = _config.get_value("audio", "master_volume", 1.0)
	sfx_volume = _config.get_value("audio", "sfx_volume", 1.0)
	music_volume = _config.get_value("audio", "music_volume", 0.7)
	sensitivity_multiplier = _config.get_value("input", "sensitivity_multiplier", 1.0)
	fullscreen = _config.get_value("display", "fullscreen", false)
	level_music_enabled = bool(_config.get_value("audio", "level_music_enabled", true))
	
	developer_mode = _config.get_value("dev", "developer_mode", false)

func save() -> void:
	_config.set_value("audio", "master_volume", master_volume)
	_config.set_value("audio", "sfx_volume", sfx_volume)
	_config.set_value("audio", "music_volume", music_volume)
	_config.set_value("audio", "level_music_enabled", level_music_enabled)
	_config.set_value("input", "sensitivity_multiplier", sensitivity_multiplier)
	_config.set_value("display", "fullscreen", fullscreen)
	_config.save(CONFIG_PATH)
	_config.set_value("dev", "developer_mode", developer_mode)
	_config.save(CONFIG_PATH)

# ==================== 应用设置 ====================

func _apply_all() -> void:
	_apply_volume("Master", master_volume)
	_apply_volume("SFX", sfx_volume)
	_apply_volume("Music", music_volume)
	_apply_fullscreen()


func _apply_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		push_warning("Settings: 找不到音频总线 " + bus_name)
		return
	# 线性值转 dB；0 时直接静音，避免 linear_to_db(0) 得到 -inf
	if linear <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func _apply_fullscreen() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# ==================== 对外接口 ====================

func set_master_volume(value: float) -> void:
	master_volume = clamp(value, 0.0, 1.0)
	_apply_volume("Master", master_volume)
	save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clamp(value, 0.0, 1.0)
	_apply_volume("SFX", sfx_volume)
	save()


func set_music_volume(value: float) -> void:
	music_volume = clamp(value, 0.0, 1.0)
	_apply_volume("Music", music_volume)
	save()


func get_mouse_sensitivity() -> float:
	# 最终灵敏度 = 基础值 × 倍数
	return BASE_SENSITIVITY * sensitivity_multiplier


func set_sensitivity_multiplier(value: float) -> void:
	sensitivity_multiplier = clamp(value, 0.1, 3.0)
	mouse_sensitivity_changed.emit(get_mouse_sensitivity())
	save()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_fullscreen()
	save()


func set_level_music_enabled(enabled: bool) -> void:
	level_music_enabled = enabled
	save()
