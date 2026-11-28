class_name WeaponAimControl
extends Node

# 右键瞄准：输入判定、切换/按住模式、FOV 过渡、武器视图同步。
# 状态只在这里；WeaponController 通过属性/包装方法转发，兼容旧调用和测试。

signal aim_changed(active: bool)

var _c = null
var _ctx: WeaponContext = null

var _aiming: bool = false
var _toggle_active: bool = false
var _base_fov: float = 75.0


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context
	if _ctx != null and _ctx.camera != null:
		_base_fov = _ctx.camera.fov


func tick(delta: float) -> void:
	if _blocked():
		_toggle_active = false
		set_aiming(false)
		update_fov(delta)
		return

	if Settings.aim_mode == Settings.AimMode.TOGGLE:
		if Input.is_action_just_pressed("aim"):
			toggle_aim()
		set_aiming(_toggle_active)
	else:
		set_aiming(Input.is_action_pressed("aim"))
	update_fov(delta)


func is_aiming() -> bool:
	return _aiming


func base_fov() -> float:
	return _base_fov


func target_fov() -> float:
	if _ctx != null and _ctx.data != null and not _ctx.data.is_melee():
		return AttachmentService.get_effective_aim_fov(_ctx.data, _ctx.state)
	return _base_fov


func set_aiming(active: bool) -> void:
	if _aiming == active:
		return
	_aiming = active
	if _ctx != null:
		_ctx.aiming = active
	_sync_to_view()
	aim_changed.emit(_aiming)


# 右键“切换”模式：进/出瞄准；按住模式调用无效
func toggle_aim() -> void:
	if Settings.aim_mode != Settings.AimMode.TOGGLE:
		return
	_toggle_active = not _toggle_active
	set_aiming(_toggle_active)


func reset_toggle() -> void:
	_toggle_active = false


func update_fov(delta: float) -> void:
	if _ctx == null or _ctx.camera == null:
		return
	var target := _base_fov
	var speed := 14.0
	if _aiming and _ctx.data != null and not _ctx.data.is_melee():
		target = target_fov()
		var ads_speed := SkillEffectService.weapon_multiplier(_ctx.data, _ctx.state, _ctx.owner_body, "ads_speed")
		speed = maxf(_ctx.data.aim_transition_speed, 0.1) * maxf(ads_speed, 0.05)
	_ctx.camera.fov = lerpf(_ctx.camera.fov, target, clampf(speed * delta, 0.0, 1.0))


func sync_to_view() -> void:
	_sync_to_view()


func _sync_to_view() -> void:
	if _ctx == null or _ctx.weapon_view == null or not _ctx.weapon_view.has_method("set_aiming"):
		return
	var anim: StringName = _ctx.data.aim_animation if _ctx.data != null else &"aim"
	_ctx.weapon_view.set_aiming(_aiming and _ctx.data != null and not _ctx.data.is_melee(), anim)


func _blocked() -> bool:
	if _ctx == null or _ctx.data == null or _ctx.data.is_melee():
		return true
	if get_tree().paused or UiState.is_open():
		return true
	# 无显示服务器（headless 测试 / 专用服务器）没有鼠标捕获，按可用处理
	if DisplayServer.get_name() == "headless":
		return false
	return Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
