extends RefCounted
class_name WeaponStatFormatter

# 武器详情的公共统计行。
# 两个面板（item_info_panel / weapon_info_panel）都从这里取核心行，
# 面板只负责标题、图标和各自特有的扩展行（改装接口、瞄具、插槽等）。


static func core_rows(wd: WeaponData, state: WeaponState, opts: Dictionary = {}) -> Array:
	var rows: Array = []
	if wd == null:
		return rows

	rows.append(_row("口径", wd.caliber if wd.caliber != "" else "—"))
	rows.append(_row("弹匣容量", str(wd.max_ammo)))

	if wd.is_melee():
		rows.append(_row("近战伤害", "%.0f" % wd.melee_damage))
		rows.append(_row("近战范围", "%.1f 米" % wd.melee_range))
		if bool(opts.get("include_melee_arc", true)):
			rows.append(_row("攻击角度", "%.0f°" % wd.melee_arc_deg))
		rows.append(_row("攻击间隔", "%.2f 秒" % wd.fire_rate))
		return rows

	var current_ammo := 0
	var current_durability := 0.0
	if state != null:
		current_ammo = state.magazine_ammo
		current_durability = state.current_durability
		rows.append(_row("当前弹匣", "%d / %d" % [current_ammo, wd.max_ammo]))
		rows.append(_row("枪管耐久", "%.0f / %.0f" % [current_durability, wd.max_durability]))
		var spread_mult := wd.get_durability_spread_multiplier(current_durability)
		if spread_mult > 1.01:
			rows.append(_row("枪管磨损散布", "×%.2f" % spread_mult))
		if wd.action_durability_enabled():
			var action_now := state.action_current(wd)
			var action_ratio := wd.get_action_ratio(action_now)
			var action_text := "%.0f / %.0f（%.0f%%）" % [action_now, wd.action_max_durability, action_ratio * 100.0]
			if wd.jam_chance > 0.0 and action_ratio < wd.jam_threshold:
				action_text += " · 卡壳风险 %.1f%%" % (wd.get_jam_chance(action_now) * 100.0)
			rows.append(_row("枪机/枪栓", action_text))
		elif not wd.is_melee():
			rows.append(_row("枪机/枪栓", "无（故障率低）"))

	rows.append(_row("射速", "%.1f 发/秒" % (1.0 / maxf(wd.fire_rate, 0.01))))
	rows.append(_row("换弹时间", "%.2f 秒" % wd.reload_time))
	rows.append(_row("射击模式", AttachmentService.get_fire_mode_display_name(wd, state)))

	var eff_spread := AttachmentService.get_effective_spread(wd, state)
	if is_equal_approx(eff_spread, wd.spread_angle):
		rows.append(_row("散布", "%.2f°" % eff_spread))
	else:
		rows.append(_row("散布", "%.2f°（基础 %.2f°）" % [eff_spread, wd.spread_angle]))

	var ammo := _loaded_ammo(wd, state)
	if bool(opts.get("include_pellets", false)) and ammo != null:
		rows.append(_row("弹丸数", str(maxi(ammo.pellets_per_shot, 1))))

	if ammo != null:
		if bool(opts.get("include_ammo_name", false)):
			rows.append(_row("弹种", ammo.display_name))
		rows.append(_row("单发伤害", "%.1f" % ammo.damage))
		if bool(opts.get("include_speed", false)):
			rows.append(_row("弹速", "%.0f m/s" % ammo.projectile_speed))

	var pitch := wd.recoil_pitch
	var yaw := wd.recoil_yaw
	if state != null and bool(opts.get("use_effective_recoil", false)):
		var eff_recoil := AttachmentService.get_effective_recoil(wd, state)
		pitch = eff_recoil.pitch
		yaw = eff_recoil.yaw
	rows.append(_row("后坐力", "上抬 %.2f° / 左右 %.2f°" % [pitch, yaw]))
	if bool(opts.get("include_recoil_max", false)):
		rows.append(_row("后坐力上限", "%.1f°" % wd.recoil_max_pitch))

	var ergonomics := wd.ergonomics
	if state != null and bool(opts.get("use_effective_ergonomics", false)):
		ergonomics = AttachmentService.get_effective_ergonomics(wd, state)
	rows.append(_row("人机功效", "%.0f / 100" % ergonomics))

	return rows


static func _row(label: String, value: String) -> Dictionary:
	return {"label": label, "value": value}


static func _loaded_ammo(wd: WeaponData, state: WeaponState) -> AmmoData:
	var ammo_id := ""
	if state != null:
		ammo_id = state.preferred_ammo_id
		if ammo_id == "":
			ammo_id = state.loaded_ammo_id
	if ammo_id == "":
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	return ContentRegistry.get_item(ammo_id) as AmmoData
