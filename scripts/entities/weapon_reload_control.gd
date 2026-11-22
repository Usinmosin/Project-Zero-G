class_name WeaponReloadControl
extends Node

# 普通换弹 / 两段式换弹状态机。
# 逐发装填在 WeaponPerRoundControl；本组件只处理“整段换弹”。
# 计时器和“正在换弹”状态在 WeaponReloadCoordinator，数据在 WeaponContext。

var _c = null
var _ctx: WeaponContext = null
var _r: WeaponReloadCoordinator = null


func setup(controller, context: WeaponContext = null, coordinator: WeaponReloadCoordinator = null) -> void:
	_c = controller
	_ctx = context
	_r = coordinator


func start_two_stage() -> void:
	if _r == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	_r.state = 1
	_r.two_stage = true
	_ctx.state.reload_stage = 1
	var t: float = _r.stage_one_time()
	_ctx.state.reload_stage_remaining = t
	_r.timer = t
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_reload(t, _r.anim_or_empty(_ctx.data.reload_stage_1_animation))
	_r.play_reload_sound()


func start_stage_two() -> void:
	if _r == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	_r.state = 1
	_r.two_stage = true
	_ctx.state.reload_stage = 2
	var t: float = _r.stage_two_time()
	_ctx.state.reload_stage_remaining = t
	_r.timer = t
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_reload(t, _r.anim_or_empty(_ctx.data.reload_stage_2_animation))


func resume_two_stage() -> void:
	if _r == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	if _ctx.state.reload_stage <= 0:
		return
	_r.state = 1
	_r.two_stage = true
	var stage: int = _ctx.state.reload_stage
	var remaining: float = _ctx.state.reload_stage_remaining
	if remaining <= 0.0:
		remaining = _r.stage_one_time() if stage == 1 else _r.stage_two_time()
	_r.timer = remaining
	var anim: StringName = _r.anim_or_empty(
		_ctx.data.reload_stage_1_animation if stage == 1 else _ctx.data.reload_stage_2_animation
	)
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_reload(remaining, anim)


func stash_stage() -> void:
	if _r == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	if _r.state != 1 or not _r.two_stage:
		return
	# 只保留“完成了第几段”，不保留半段进度
	var stage: int = clampi(_ctx.state.reload_stage, 1, 2)
	_ctx.state.reload_stage = stage
	_ctx.state.reload_stage_remaining = _r.stage_two_time() if stage >= 2 else _r.stage_one_time()


func advance(delta: float) -> void:
	if _r == null or _ctx == null or _r.state != 1:
		return
	_r.timer -= delta
	if _ctx.state != null and _r.two_stage:
		_ctx.state.reload_stage_remaining = maxf(_r.timer, 0.0)
	if _r.timer > 0.0:
		return
	if _r.two_stage and _ctx.state != null and _ctx.state.reload_stage == 1:
		start_stage_two()
	else:
		finish()


func apply_pending() -> void:
	if _c == null or _ctx == null or _ctx.state == null or _ctx.data == null:
		return
	if _ctx.state.pending_reload_amount <= 0 or _ctx.state.pending_reload_ammo_id == "":
		return
	if _ctx.inventory == null:
		clear_pending()
		return
	var ammo_id: String = _ctx.state.pending_reload_ammo_id
	var capacity: int = _ctx.capacity()
	var need: int = maxi(capacity - _ctx.state.magazine_ammo, 0)
	var amount: int = mini(mini(_ctx.state.pending_reload_amount, need), _ctx.count_inventory_ammo(ammo_id))
	if amount > 0 and _ctx.inventory.remove_item(ammo_id, amount):
		_ctx.state.magazine_ammo += amount
		_ctx.state.loaded_ammo_id = ammo_id
	clear_pending()


func clear_pending() -> void:
	if _ctx == null or _ctx.state == null:
		return
	_ctx.state.pending_reload_ammo_id = ""
	_ctx.state.pending_reload_amount = 0


func finish() -> void:
	if _r == null or _c == null:
		return
	apply_pending()
	_r.state = 0
	_r.two_stage = false
	if _r.per_round_control != null:
		_r.per_round_control.reset()
	if _ctx != null and _ctx.state != null:
		_ctx.state.reload_stage = 0
		_ctx.state.reload_stage_remaining = 0.0
	if _ctx != null and _ctx.weapon_view != null:
		_ctx.weapon_view.play_idle()
	if _ctx != null and _ctx.state != null:
		_c.ammo_changed.emit(_ctx.state.magazine_ammo, _ctx.capacity())
	EventBus.skill_exp_gained.emit("reloading", 5.0)
