class_name WeaponActivation
extends Node

# 切枪后的“激活/表现”：写入当前武器、补默认弹种、刷新 HUD/视图、续接两段式换弹。
# 只做激活，槽位校验和换弹取消仍在 WeaponController。

var _c = null
var _ctx: WeaponContext = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context


func activate(target_stack: ItemStack) -> void:
	if _c == null or _ctx == null or target_stack == null:
		return
	var data := target_stack.item as WeaponData
	if data == null or target_stack.weapon_state == null:
		return

	_c._current_data = data
	_c._current_state = target_stack.weapon_state
	_ctx.set_weapon(_c._current_data, _c._current_state)
	_c._ensure_fire_mode()

	if _c.is_aiming() and data.is_melee():
		if _c._aim_control != null:
			_c._aim_control.reset_toggle()
		_c.set_aiming(false)

	# 兼容旧档：没有选择弹种时用已装弹/默认弹
	if _c._current_state.preferred_ammo_id == "":
		_c._current_state.preferred_ammo_id = _c._current_state.loaded_ammo_id
	if _c._current_state.preferred_ammo_id == "":
		_c._current_state.preferred_ammo_id = ContentRegistry.find_ammo_id_for_caliber(data.caliber)

	# 如果弹匣里有子弹，但没记录子弹 ID（开局初始化），自动按口径推断
	if _c._current_state.magazine_ammo > 0 and _c._current_state.loaded_ammo_id == "":
		_c._current_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(data.caliber)

	_c.weapon_changed.emit(_c.get_current_display_name())
	_c.ammo_changed.emit(_c._current_state.magazine_ammo, _ctx.capacity())

	# 通知视觉层更换动画
	if _ctx.weapon_view != null:
		_ctx.weapon_view.set_weapon_frames(
			data.sprite_frames, data.tint_color, data.is_melee(),
			data.screen_offset, data.screen_scale, data.sprite_offset
		)
		var mods := SkillEffectService.weapon_modifiers(data, _c._current_state, _ctx.owner_body)
		var sway_mult := float(mods.get("totals", {}).get("sway", 1.0))
		_ctx.weapon_view.set_handling(AttachmentService.get_effective_ergonomics(data, _c._current_state), sway_mult)
		_c._refresh_attachment_overlay()
		_ctx.weapon_view.play_idle()
		_c._sync_aim_to_view()

	# 切回来时继续未完成的两段式换弹
	if _c._current_state.reload_stage > 0 and data.two_stage_reload:
		_c._resume_two_stage_reload()
	else:
		_c._current_state.reload_stage = 0
		_c._current_state.reload_stage_remaining = 0.0
