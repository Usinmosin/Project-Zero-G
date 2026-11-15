class_name AttachmentService

# 配件系统核心：安装/卸载、有效标签、属性修正。
# 配件是 AttachmentData（也是 ItemData），每把枪的已安装配件存 WeaponState.installed_attachments。
# 纯静态函数；Mod 作者只需在 data/attachments/ 加 .tres（未来 user://mods）。


static func get_attachment(id: String) -> AttachmentData:
	return ContentRegistry.get_item(id) as AttachmentData


static func all_attachments() -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	for item in ContentRegistry.get_all_items():
		if item is AttachmentData:
			out.append(item)
	out.sort_custom(func(a: AttachmentData, b: AttachmentData): return a.display_name < b.display_name)
	return out


static func get_installed(state: WeaponState) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	if state == null:
		return out
	for id in state.installed_attachments:
		var att := get_attachment(id)
		if att != null:
			out.append(att)
	return out


static func get_installed_in_slot(state: WeaponState, slot_id: String, parent_id: String = "") -> AttachmentData:
	if state == null:
		return null
	for att in get_installed(state):
		if att.slot_id != slot_id:
			continue
		if str(state.attachment_parents.get(att.id, "")) == parent_id:
			return att
	return null


static func get_parent_id(state: WeaponState, attachment_id: String) -> String:
	if state == null:
		return ""
	return str(state.attachment_parents.get(attachment_id, ""))


static func get_children(state: WeaponState, parent_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	if state == null:
		return out
	for att in get_installed(state):
		if str(state.attachment_parents.get(att.id, "")) == parent_id:
			out.append(att)
	return out


static func is_slot_occupied(state: WeaponState, slot_id: String, parent_id: String = "") -> bool:
	return get_installed_in_slot(state, slot_id, parent_id) != null


# 兼容某个接口的配件（未安装状态）
static func attachments_for_slot(slot_id: String) -> Array[AttachmentData]:
	var out: Array[AttachmentData] = []
	for att in all_attachments():
		if att.fits_slot(slot_id):
			out.append(att)
	return out


static func can_install(data: WeaponData, state: WeaponState, attachment: AttachmentData, parent_id: String = "") -> bool:
	if data == null or state == null or attachment == null:
		return false
	if not data.modding_enabled:
		return false
	if state.installed_attachments.has(attachment.id):
		return false
	if parent_id == "":
		if not data.accepts_attachment(attachment):
			return false
		if is_slot_occupied(state, attachment.slot_id):
			return false
		return true
	var parent := get_attachment(parent_id)
	if parent == null or not parent.is_adapter():
		return false
	if not parent.accepts_inner(attachment):
		return false
	if is_slot_occupied(state, parent.adapter_slot_id, parent_id):
		return false
	return true


static func install(data: WeaponData, state: WeaponState, attachment: AttachmentData, parent_id: String = "") -> bool:
	if not can_install(data, state, attachment, parent_id):
		return false
	state.installed_attachments.append(attachment.id)
	if parent_id != "":
		state.attachment_parents[attachment.id] = parent_id
	return true


static func uninstall_group(state: WeaponState, slot_id: String, parent_id: String = "") -> Array[AttachmentData]:
	var removed: Array[AttachmentData] = []
	if state == null:
		return removed
	var direct := get_installed_in_slot(state, slot_id, parent_id)
	if direct == null:
		return removed
	_collect_uninstall(state, direct, removed)
	for att in removed:
		state.installed_attachments.erase(att.id)
		state.attachment_parents.erase(att.id)
	return removed


static func _collect_uninstall(state: WeaponState, att: AttachmentData, out: Array[AttachmentData]) -> void:
	out.append(att)
	for child in get_children(state, att.id):
		_collect_uninstall(state, child, out)


static func uninstall(state: WeaponState, slot_id: String, parent_id: String = "") -> AttachmentData:
	var removed := uninstall_group(state, slot_id, parent_id)
	return removed[0] if not removed.is_empty() else null


# ==================== 有效标签 ====================

static func get_effective_tags(data: WeaponData, state: WeaponState) -> Array[String]:
	var out: Array[String] = []
	if data != null:
		for tag in data.tags:
			if tag != "" and not out.has(tag):
				out.append(tag)
	for att in get_installed(state):
		for tag in att.granted_tags:
			if tag != "" and not out.has(tag):
				out.append(tag)
	return out


static func get_tag_exp_multiplier(data: WeaponData, state: WeaponState, tag: String) -> float:
	if data != null and data.tags.has(tag):
		return 1.0
	if get_effective_tags(data, state).has(tag):
		return data.mod_tag_exp_multiplier if data != null else 0.6
	return 1.0


static func is_mod_tag(data: WeaponData, state: WeaponState, tag: String) -> bool:
	var base := data.tags if data != null else []
	return get_effective_tags(data, state).has(tag) and not base.has(tag)


# ==================== 属性修正 ====================

static func get_effective_ergonomics(data: WeaponData, state: WeaponState) -> float:
	var value := data.ergonomics if data != null else 50.0
	for att in get_installed(state):
		value += att.ergonomics_delta
	return clampf(value, 0.0, 100.0)


static func get_effective_recoil(data: WeaponData, state: WeaponState) -> Dictionary:
	var pitch := data.recoil_pitch if data != null else 1.8
	var yaw := data.recoil_yaw if data != null else 0.4
	var recovery := data.recoil_recovery if data != null else 9.0
	for att in get_installed(state):
		pitch *= att.recoil_pitch_mult
		yaw *= att.recoil_yaw_mult
		recovery *= att.recoil_recovery_mult
	return {"pitch": pitch, "yaw": yaw, "recovery": recovery}


static func get_effective_fire_rate(data: WeaponData, state: WeaponState) -> float:
	var rate := data.fire_rate if data != null else 0.15
	for att in get_installed(state):
		rate *= att.fire_rate_mult
	return maxf(rate, 0.01)


# 连发权：改件覆盖 > 武器 .tres 的 auto_fire
static func get_effective_auto_fire(data: WeaponData, state: WeaponState) -> bool:
	var auto := data.auto_fire if data != null else false
	for att in get_installed(state):
		if att.fire_mode_override == AttachmentData.FireModeOverride.FULL_AUTO:
			auto = true
		elif att.fire_mode_override == AttachmentData.FireModeOverride.SEMI:
			auto = false
	return auto


static func get_effective_mag_capacity(data: WeaponData, state: WeaponState) -> int:
	var cap := data.max_ammo if data != null else 30
	for att in get_installed(state):
		cap += att.magazine_ammo_bonus
	return maxi(cap, 1)


static func get_effective_weight(data: WeaponData, state: WeaponState) -> float:
	var w := data.weight if data != null else 0.0
	for att in get_installed(state):
		w += att.weight_delta
	return maxf(w, 0.0)
