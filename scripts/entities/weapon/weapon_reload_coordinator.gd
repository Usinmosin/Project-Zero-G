class_name WeaponReloadCoordinator
extends Node

# 换弹总控：持有“正在换弹”状态和计时器，按武器配置分派给
# WeaponReloadControl（普通/两段式）或 WeaponPerRoundControl（逐发）。
# 控制器只保留同名包装，兼容测试和旧调用。

var _c = null
var _ctx: WeaponContext = null

var state: int = 0          # 0 = IDLE, 1 = RELOADING（对应 WeaponController.State）
var timer: float = 0.0
var two_stage: bool = false

var reload_control: WeaponReloadControl = null
var per_round_control: WeaponPerRoundControl = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context

	reload_control = WeaponReloadControl.new()
	reload_control.name = "ReloadControl"
	add_child(reload_control)
	reload_control.setup(controller, context, self)

	per_round_control = WeaponPerRoundControl.new()
	per_round_control.name = "PerRoundReload"
	add_child(per_round_control)
	per_round_control.setup(controller, context, self)


func is_reloading() -> bool:
	return state == 1


# 武器 .tres 的主换弹动画为空 => 所有换弹都不播动画（用隐藏表现）
func anim_or_empty(anim: StringName) -> StringName:
	if _ctx == null or _ctx.data == null or _ctx.data.reload_animation == &"":
		return &""
	return anim


func stage_one_time() -> float:
	return WeaponReloadService.stage_one_time(_ctx.data, _reload_mult())


func stage_two_time() -> float:
	return WeaponReloadService.stage_two_time(_ctx.data, _reload_mult())


func per_round_step_time() -> float:
	return WeaponReloadService.per_round_step_time(_ctx.data, _reload_mult())


func should_load_per_round(reload_amount: int) -> bool:
	return WeaponReloadService.should_load_per_round(_ctx.data, _ctx.state, reload_amount)


func play_reload_sound() -> void:
	if _ctx == null or _ctx.reload_player == null or _ctx.data == null or _ctx.data.reload_sound == null:
		return
	_ctx.reload_player.stream = _ctx.data.reload_sound
	_ctx.reload_player.play()


# ==================== 启动换弹 ====================
func try_reload() -> void:
	if state == 1 or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	var capacity := _ctx.capacity()
	if _ctx.state.magazine_ammo >= capacity:
		return
	var needed := capacity - _ctx.state.magazine_ammo

	if _ctx.inventory == null:
		return

	# 当前选择弹种；没货时回退到同口径默认弹
	var ammo_id := WeaponAmmoService.selected_ammo_id(_ctx.data, _ctx.state)
	if ammo_id == "" or _ctx.count_inventory_ammo(ammo_id) <= 0:
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_ctx.data.caliber)
	if ammo_id == "":
		print("未知口径，无法换弹")
		return
	var available_ammo := _ctx.count_inventory_ammo(ammo_id)
	if available_ammo <= 0:
		print("没子弹了！")
		return

	var reload_amount: int = mini(needed, available_ammo)
	var was_empty := _ctx.state.magazine_ammo <= 0

	# 逐发装填：弹匣高于阈值时一发一发压，低于阈值走一次多装
	if should_load_per_round(reload_amount):
		per_round_control.start(ammo_id)
		return

	# 换弹期间不扣备弹、不补弹匣：先记录，换弹真正完成时再结算
	_ctx.state.pending_reload_ammo_id = ammo_id
	_ctx.state.pending_reload_amount = reload_amount

	if _ctx.data.two_stage_reload:
		reload_control.start_two_stage()
	else:
		state = 1
		two_stage = false
		var reload_time := WeaponReloadService.total_time(_ctx.data, _reload_mult())
		timer = reload_time
		_ctx.state.reload_stage = 0
		_ctx.state.reload_stage_remaining = 0.0
		var anim: StringName = &"" if _ctx.data.reload_animation == &"" else (
			_ctx.data.reload_empty_animation if was_empty else _ctx.data.reload_tactical_animation
		)
		if _ctx.weapon_view != null:
			_ctx.weapon_view.play_reload(reload_time, anim)
		play_reload_sound()


func start_two_stage() -> void:
	reload_control.start_two_stage()


func start_stage_two() -> void:
	reload_control.start_stage_two()


func resume_two_stage() -> void:
	reload_control.resume_two_stage()


func stash_stage() -> void:
	reload_control.stash_stage()


func cancel_per_round() -> void:
	per_round_control.cancel()


func reset_per_round() -> void:
	per_round_control.reset()


func is_per_round_reloading() -> bool:
	return per_round_control != null and per_round_control.is_active()


# ==================== 推进 / 完成 ====================
func advance(delta: float) -> void:
	if state != 1:
		return
	if per_round_control != null and per_round_control.is_active():
		per_round_control.tick(delta)
		return
	if reload_control != null:
		reload_control.advance(delta)


func apply_pending() -> void:
	if reload_control != null:
		reload_control.apply_pending()


func clear_pending() -> void:
	if reload_control != null:
		reload_control.clear_pending()


func finish() -> void:
	if reload_control != null:
		reload_control.finish()


# ==================== 进度 ====================
func progress() -> Dictionary:
	if _ctx == null or _ctx.data == null or state != 1:
		return {"active": false, "mode": "none", "two_stage": false, "stage": 0,
			"stage_progress": 0.0, "overall": 0.0, "split": 0.5,
			"rounds_total": 0, "rounds_done": 0}
	if per_round_control != null and per_round_control.is_active():
		return per_round_control.progress()
	var total := WeaponReloadService.total_time(_ctx.data, _reload_mult())
	if not two_stage:
		return {
			"active": true, "mode": "single", "two_stage": false, "stage": 0,
			"stage_progress": clampf(1.0 - timer / total, 0.0, 1.0),
			"overall": clampf(1.0 - timer / total, 0.0, 1.0),
			"split": 1.0, "rounds_total": 0, "rounds_done": 0,
		}
	var s1 := stage_one_time()
	var s2 := stage_two_time()
	var stage := clampi(_ctx.state.reload_stage, 1, 2) if _ctx.state != null else 1
	var stage_total := s1 if stage == 1 else s2
	var stage_progress := clampf(1.0 - timer / maxf(stage_total, 0.01), 0.0, 1.0)
	var elapsed_before := 0.0 if stage == 1 else s1
	var overall := clampf((elapsed_before + stage_total * stage_progress) / total, 0.0, 1.0)
	return {
		"active": true, "mode": "two_stage", "two_stage": true, "stage": stage,
		"stage_progress": stage_progress, "overall": overall,
		"split": clampf(s1 / total, 0.05, 0.95),
		"rounds_total": 0, "rounds_done": 0,
	}


func _reload_mult() -> float:
	if _ctx == null:
		return 1.0
	var skill_speed := SkillEffectService.weapon_multiplier(_ctx.data, _ctx.state, _ctx.owner_body, "reload_speed")
	return float(_ctx.limb_penalties()["reload"]) * TurnService.get_effect_multiplier("reload_time_mult") / maxf(skill_speed, 0.01)
