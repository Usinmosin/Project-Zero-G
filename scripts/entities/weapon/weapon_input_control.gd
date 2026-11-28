class_name WeaponInputControl
extends Node

# 武器输入分发：每帧冷却/换弹/瞄准 + 开火键，数字键切枪。
# 只做输入判定，具体动作仍调用 WeaponController 的包装方法。

var _c = null


func setup(controller) -> void:
	_c = controller


func tick(delta: float) -> void:
	if _c == null:
		return
	# 手持投掷物时，左键投掷；不处理换弹/瞄准/开火。
	if _c.has_method("has_held_throwable") and _c.has_held_throwable():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("fire"):
			_c.throw_held_throwable()
		return
	if _c._fire_cooldown > 0.0:
		_c._fire_cooldown -= delta

	# 换弹计时；两段式换弹允许切枪，阶段存在 WeaponState 里
	if _c._state == _c.State.RELOADING:
		_c._advance_reload(delta)

	# 右键瞄准（换弹时也可以保持）
	_c._update_aiming(delta)

	# R：换弹。换弹种走 X 弹种 UI。
	if Input.is_action_just_pressed("reload"):
		_c._try_reload()

	# B：切换射击模式（单发 / 连发 / 双击发）
	if Input.is_action_just_pressed("fire_mode"):
		_c.toggle_fire_mode()

	# 换弹中不允许开火
	if _c._state == _c.State.RELOADING:
		return

	# 只有鼠标捕获状态下才能开火
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _c._current_data == null:
		return

	# 射击模式：AUTO 按住连发，SEMI / DOUBLE 点一下
	if _c.get_effective_fire_mode() == WeaponData.FireMode.AUTO:
		if Input.is_action_pressed("fire"):
			_c._try_fire()
	else:
		if Input.is_action_just_pressed("fire"):
			_c._try_fire()


func handle_key(event: InputEvent) -> void:
	if _c == null or _c.get_tree().paused:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var hotkey := keycode_to_hotkey(key_event.physical_keycode)
	if hotkey < 0:
		hotkey = keycode_to_hotkey(key_event.keycode)
	if hotkey < 0:
		return
	var quickbar = _c.get_tree().get_first_node_in_group("quick_use_bar")
	if quickbar != null and quickbar.has_method("has_binding_for_key") and quickbar.has_binding_for_key(hotkey):
		return
	var slot: int = _c._find_slot_by_hotkey(hotkey)
	if slot >= 0:
		_c._switch_to(slot)
		_c.get_viewport().set_input_as_handled()


func keycode_to_hotkey(code: int) -> int:
	match code:
		KEY_1: return 1
		KEY_2: return 2
		KEY_3: return 3
		KEY_4: return 4
		KEY_5: return 5
		KEY_6: return 6
		KEY_7: return 7
		KEY_8: return 8
		KEY_9: return 9
		KEY_0: return 0
	return -1
