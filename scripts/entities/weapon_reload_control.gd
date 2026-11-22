class_name WeaponReloadControl
extends Node

# 普通换弹 / 两段式换弹状态机。
# 逐发装填在 WeaponPerRoundControl；本组件只处理“整段换弹”。
# 状态仍存放在 WeaponController 上，保持测试/旧代码兼容。

var _c = null


func setup(controller, _context = null) -> void:
	_c = controller


func start_two_stage() -> void:
	if _c == null:
		return
	_c._state = _c.State.RELOADING
	_c._reload_is_two_stage = true
	_c._current_state.reload_stage = 1
	var t: float = _c._stage_one_time()
	_c._current_state.reload_stage_remaining = t
	_c._reload_timer = t
	if _c._weapon_view != null:
		_c._weapon_view.play_reload(t, _c._reload_anim_or_empty(_c._current_data.reload_stage_1_animation))
	_c._play_reload_sound()


func start_stage_two() -> void:
	if _c == null or _c._current_data == null or _c._current_state == null:
		return
	_c._state = _c.State.RELOADING
	_c._reload_is_two_stage = true
	_c._current_state.reload_stage = 2
	var t: float = _c._stage_two_time()
	_c._current_state.reload_stage_remaining = t
	_c._reload_timer = t
	if _c._weapon_view != null:
		_c._weapon_view.play_reload(t, _c._reload_anim_or_empty(_c._current_data.reload_stage_2_animation))


func resume_two_stage() -> void:
	if _c == null or _c._current_state == null or _c._current_state.reload_stage <= 0:
		return
	_c._state = _c.State.RELOADING
	_c._reload_is_two_stage = true
	var stage: int = _c._current_state.reload_stage
	var remaining: float = _c._current_state.reload_stage_remaining
	if remaining <= 0.0:
		remaining = _c._stage_one_time() if stage == 1 else _c._stage_two_time()
	_c._reload_timer = remaining
	var anim: StringName = _c._reload_anim_or_empty(_c._current_data.reload_stage_1_animation if stage == 1 else _c._current_data.reload_stage_2_animation)
	if _c._weapon_view != null:
		_c._weapon_view.play_reload(remaining, anim)


func stash_stage() -> void:
	if _c == null or _c._state != _c.State.RELOADING or not _c._reload_is_two_stage or _c._current_state == null:
		return
	# 只保留“完成了第几段”，不保留半段进度
	var stage: int = clampi(_c._current_state.reload_stage, 1, 2)
	_c._current_state.reload_stage = stage
	_c._current_state.reload_stage_remaining = _c._stage_two_time() if stage >= 2 else _c._stage_one_time()


func advance(delta: float) -> void:
	if _c == null or _c._state != _c.State.RELOADING:
		return
	_c._reload_timer -= delta
	if _c._current_state != null and _c._reload_is_two_stage:
		_c._current_state.reload_stage_remaining = maxf(_c._reload_timer, 0.0)
	if _c._reload_timer > 0.0:
		return
	if _c._reload_is_two_stage and _c._current_state != null and _c._current_state.reload_stage == 1:
		start_stage_two()
	else:
		finish()


func apply_pending() -> void:
	if _c == null or _c._current_state == null or _c._current_data == null:
		return
	if _c._current_state.pending_reload_amount <= 0 or _c._current_state.pending_reload_ammo_id == "":
		return
	var player: Node = _c.get_parent()
	if player == null or player.inventory == null:
		clear_pending()
		return
	var ammo_id: String = _c._current_state.pending_reload_ammo_id
	var capacity: int = AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state)
	var need: int = maxi(capacity - _c._current_state.magazine_ammo, 0)
	var amount: int = mini(mini(_c._current_state.pending_reload_amount, need), _c.count_inventory_ammo(ammo_id))
	if amount > 0 and player.inventory.remove_item(ammo_id, amount):
		_c._current_state.magazine_ammo += amount
		_c._current_state.loaded_ammo_id = ammo_id
	clear_pending()


func clear_pending() -> void:
	if _c == null or _c._current_state == null:
		return
	_c._current_state.pending_reload_ammo_id = ""
	_c._current_state.pending_reload_amount = 0


func finish() -> void:
	if _c == null:
		return
	apply_pending()
	_c._state = _c.State.IDLE
	_c._reload_is_two_stage = false
	if _c._per_round_control != null:
		_c._per_round_control.reset()
	if _c._current_state != null:
		_c._current_state.reload_stage = 0
		_c._current_state.reload_stage_remaining = 0.0
	if _c._weapon_view != null:
		_c._weapon_view.play_idle()
	_c.ammo_changed.emit(_c._current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state))
	EventBus.skill_exp_gained.emit("reloading", 5.0)
