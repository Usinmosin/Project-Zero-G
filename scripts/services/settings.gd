extends Node

var developer_mode: bool = false

# Settings 全局单例：管理音量、灵敏度、全屏、按键绑定、瞄准方式、HUD 显示方式，并持久化到 user://settings.cfg

# 鼠标灵敏度变化时通知订阅方（主要是 player.gd）
signal mouse_sensitivity_changed(value: float)
# 物品列表的分类 / 排序变化时通知所有列表刷新
signal inventory_view_changed(category: String, sort_mode: String)
# 快捷栏 / 健康 UI 的显示方式变化（HUD 立即应用，不用重开场景）
signal hud_display_changed()
signal bullet_hole_settings_changed

# 灵敏度基础值，最终值 = 基础值 × 倍数
const BASE_SENSITIVITY := 0.0012
const CONFIG_PATH := "user://settings.cfg"

# 瞄准方式
enum AimMode { HOLD = 0, TOGGLE = 1 }

# HUD 元素的显示方式：持续 / 按情境自动显示 / 始终隐藏
enum HudMode { ALWAYS = 0, AUTO = 1, HIDDEN = 2 }

# 可自定义的按键（顺序即设置界面里的顺序）
const BINDABLE_ACTIONS := [
	{"id": "move_forward", "label": "前进"},
	{"id": "move_back", "label": "后退"},
	{"id": "move_left", "label": "左移"},
	{"id": "move_right", "label": "右移"},
	{"id": "jump", "label": "跳跃"},
	{"id": "sprint", "label": "奔跑"},
	{"id": "crouch", "label": "下蹲"},
	{"id": "fire", "label": "开火"},
	{"id": "aim", "label": "瞄准"},
	{"id": "reload", "label": "换弹"},
	{"id": "fire_mode", "label": "切换射击模式"},
	{"id": "interact", "label": "互动 / 搜刮"},
	{"id": "drop_weapon", "label": "丢弃武器"},
	{"id": "ammo_switch", "label": "切换弹种"},
	{"id": "inventory", "label": "背包"},
]

# 当前设置
var master_volume: float = 1.0
var sfx_volume: float = 1.0
var music_volume: float = 0.7
var sensitivity_multiplier: float = 1.0
var fullscreen: bool = false
var level_music_enabled: bool = true   # 进入关卡时切换关卡音乐（默认开）
var aim_mode: int = AimMode.HOLD       # 右键瞄准：按住 / 切换
var quick_bar_mode: int = HudMode.ALWAYS     # 快捷栏：持续 / 激活后 5 秒 / 隐藏
var health_hud_mode: int = HudMode.ALWAYS    # 健康 UI：持续 / 受伤时 / 隐藏
var max_bullet_holes: int = 1024              # 场景内最多保留多少弹孔（本机实测 2048 仍很轻）
var bullet_hole_lifetime: float = 60.0        # 单个弹孔存在秒数
var inventory_category: String = "all"       # 物品列表：当前分类
var inventory_sort: String = "category"      # 物品列表：排序方式

# 按键重绑：action -> "key:87" / "mouse:1"（空 = 用项目默认）
var key_overrides: Dictionary = {}

# 内部：ConfigFile 实例，只用于读写
var _config := ConfigFile.new()
# 项目默认按键（启动时抓一份，用于“恢复默认”）
var _default_events: Dictionary = {}


func _ready() -> void:
	# 启动时先加载已保存的设置并应用
	_load()
	_apply_all()
	_capture_input_defaults()
	_apply_key_overrides()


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
	aim_mode = clampi(int(_config.get_value("input", "aim_mode", AimMode.HOLD)), 0, 1)
	quick_bar_mode = clampi(int(_config.get_value("ui", "quick_bar_mode", HudMode.ALWAYS)), HudMode.ALWAYS, HudMode.HIDDEN)
	health_hud_mode = clampi(int(_config.get_value("ui", "health_hud_mode", HudMode.ALWAYS)), HudMode.ALWAYS, HudMode.HIDDEN)
	max_bullet_holes = clampi(int(_config.get_value("decals", "max_bullet_holes", 1024)), 32, 2048)
	bullet_hole_lifetime = clampf(float(_config.get_value("decals", "bullet_hole_lifetime", 60.0)), 5.0, 180.0)
	inventory_category = str(_config.get_value("ui", "inventory_category", "all"))
	inventory_sort = str(_config.get_value("ui", "inventory_sort", "category"))

	key_overrides.clear()
	for entry in BINDABLE_ACTIONS:
		var action: String = entry["id"]
		var spec := str(_config.get_value("input", "bind_" + action, ""))
		if spec != "":
			key_overrides[action] = spec

	developer_mode = _config.get_value("dev", "developer_mode", false)

func save() -> void:
	_config.set_value("audio", "master_volume", master_volume)
	_config.set_value("audio", "sfx_volume", sfx_volume)
	_config.set_value("audio", "music_volume", music_volume)
	_config.set_value("audio", "level_music_enabled", level_music_enabled)
	_config.set_value("input", "sensitivity_multiplier", sensitivity_multiplier)
	_config.set_value("input", "aim_mode", aim_mode)
	_config.set_value("ui", "quick_bar_mode", quick_bar_mode)
	_config.set_value("ui", "health_hud_mode", health_hud_mode)
	_config.set_value("decals", "max_bullet_holes", max_bullet_holes)
	_config.set_value("decals", "bullet_hole_lifetime", bullet_hole_lifetime)
	_config.set_value("ui", "inventory_category", inventory_category)
	_config.set_value("ui", "inventory_sort", inventory_sort)
	for entry in BINDABLE_ACTIONS:
		var action: String = entry["id"]
		_config.set_value("input", "bind_" + action, str(key_overrides.get(action, "")))
	_config.set_value("display", "fullscreen", fullscreen)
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


# ==================== 按键绑定 ====================

func get_action_binding_spec(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		var spec := _spec_from_event(ev)
		if spec != "":
			return spec
	return ""


func get_action_binding_text(action: String) -> String:
	return spec_to_text(get_action_binding_spec(action))


# 改一个动作的按键；和别的动作撞键时两者交换，保证一个键只做一件事
func set_action_binding(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	var spec := _spec_from_event(event)
	if spec == "":
		return
	var old_spec := get_action_binding_spec(action)
	if spec == old_spec:
		return
	for entry in BINDABLE_ACTIONS:
		var other: String = entry["id"]
		if other == action:
			continue
		if get_action_binding_spec(other) == spec:
			if old_spec == "":
				InputMap.action_erase_events(other)
				key_overrides.erase(other)
			else:
				_assign_binding(other, old_spec)
	_assign_binding(action, spec)
	save()


# 恢复项目默认按键
func reset_keybindings() -> void:
	key_overrides.clear()
	for entry in BINDABLE_ACTIONS:
		var action: String = entry["id"]
		if not _default_events.has(action):
			continue
		InputMap.action_erase_events(action)
		for ev in _default_events[action]:
			InputMap.action_add_event(action, ev)
	save()


func set_aim_mode(mode: int) -> void:
	aim_mode = clampi(mode, 0, 1)
	save()


func set_quick_bar_mode(mode: int) -> void:
	quick_bar_mode = clampi(mode, HudMode.ALWAYS, HudMode.HIDDEN)
	save()
	hud_display_changed.emit()


func set_health_hud_mode(mode: int) -> void:
	health_hud_mode = clampi(mode, HudMode.ALWAYS, HudMode.HIDDEN)
	save()
	hud_display_changed.emit()


func set_max_bullet_holes(value: int) -> void:
	var next := clampi(value, 32, 2048)
	if next == max_bullet_holes:
		return
	max_bullet_holes = next
	save()
	bullet_hole_settings_changed.emit()


func set_bullet_hole_lifetime(value: float) -> void:
	var next := clampf(value, 5.0, 180.0)
	if is_equal_approx(next, bullet_hole_lifetime):
		return
	bullet_hole_lifetime = next
	save()
	bullet_hole_settings_changed.emit()


# 物品列表分类 / 排序（仓库、背包、局内 Tab 共用同一份偏好）
func set_inventory_view(category: String, sort_mode: String) -> void:
	if inventory_category == category and inventory_sort == sort_mode:
		return
	inventory_category = category
	inventory_sort = sort_mode
	save()
	inventory_view_changed.emit(inventory_category, inventory_sort)


# "key:87" / "mouse:1" → 界面显示文本
static func spec_to_text(spec: String) -> String:
	if spec.begins_with("key:"):
		var text := OS.get_keycode_string(int(spec.substr(4)))
		return text if text != "" else "未绑定"
	if spec.begins_with("mouse:"):
		match int(spec.substr(6)):
			MOUSE_BUTTON_LEFT:
				return "鼠标左键"
			MOUSE_BUTTON_RIGHT:
				return "鼠标右键"
			MOUSE_BUTTON_MIDDLE:
				return "鼠标中键"
			MOUSE_BUTTON_XBUTTON1:
				return "鼠标侧键 1"
			MOUSE_BUTTON_XBUTTON2:
				return "鼠标侧键 2"
			_:
				return "鼠标键"
	return "未绑定"


func _assign_binding(action: String, spec: String) -> void:
	var ev := _event_from_spec(spec)
	if ev == null:
		return
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev)
	key_overrides[action] = spec


static func _spec_from_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		return "key:%d" % code if code != 0 else ""
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return ""


static func _event_from_spec(spec: String) -> InputEvent:
	if spec.begins_with("key:"):
		var key_ev := InputEventKey.new()
		key_ev.physical_keycode = int(spec.substr(4))
		return key_ev
	if spec.begins_with("mouse:"):
		var mouse_ev := InputEventMouseButton.new()
		mouse_ev.button_index = int(spec.substr(6))
		return mouse_ev
	return null


func _capture_input_defaults() -> void:
	_default_events.clear()
	for entry in BINDABLE_ACTIONS:
		var action: String = entry["id"]
		if InputMap.has_action(action):
			_default_events[action] = InputMap.action_get_events(action)


func _apply_key_overrides() -> void:
	for action in key_overrides.keys():
		var spec := str(key_overrides[action])
		if spec != "":
			_assign_binding(action, spec)
