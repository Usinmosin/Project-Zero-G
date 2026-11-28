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
		var barrel_part := AttachmentService.barrel_part(state)
		var barrel_current := AttachmentService.barrel_durability(wd, state)
		var barrel_max := AttachmentService.barrel_max_durability(wd, state)
		var barrel_name := "原装枪管" if barrel_part == null else barrel_part.display_name
		rows.append(_row("枪管（%s）" % barrel_name, "%.0f / %.0f" % [barrel_current, barrel_max]))
		var spread_mult := AttachmentService.barrel_spread_multiplier(wd, state)
		if spread_mult > 1.01:
			rows.append(_row("枪管磨损散布", "×%.2f" % spread_mult))
		if wd.action_durability_enabled():
			var action_part := AttachmentService.action_part(state)
			var action_now := AttachmentService.action_durability(wd, state)
			var action_max := AttachmentService.action_max_durability(wd, state)
			var action_ratio := 1.0 if action_max <= 0.0 else action_now / action_max
			var action_name := "原装枪机" if action_part == null else action_part.display_name
			var action_text := "%.0f / %.0f（%.0f%%）" % [action_now, action_max, action_ratio * 100.0]
			var jam := AttachmentService.jam_chance(wd, state)
			if jam > 0.0:
				action_text += " · 卡壳风险 %.1f%%" % (jam * 100.0)
			rows.append(_row("枪机/枪栓（%s）" % action_name, action_text))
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
