class_name AttachmentService

# 配件系统核心：安装/卸载、有效标签、属性修正。
# 配件是 AttachmentData（也是 ItemData），每把枪的已安装配件存 WeaponState.installed_attachments。
# 纯静态函数；Mod 作者只需在 data/attachments/ 加 .tres（未来 user://mods）。

# 有效属性缓存：同一把枪（data 实例）+ 同一配件列表 + 同一射击模式只算一次。
# 换配件/切模式会生成新 key；install/uninstall 额外清空，避免缓存无限增长。
static var _stats_cache: Dictionary = {}
const STATS_CACHE_LIMIT := 256


static func clear_cache() -> void:
	_stats_cache.clear()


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


static func install(data: WeaponData, state: WeaponState, attachment: AttachmentData, parent_id: String = "", durability: float = -1.0) -> bool:
	if not can_install(data, state, attachment, parent_id):
		return false
	state.installed_attachments.append(attachment.id)
	if parent_id != "":
		state.attachment_parents[attachment.id] = parent_id
	# 部件自带耐久：-1 = 满耐久，否则继承物品上带的磨损
	if attachment.part_max_durability > 0.0:
		var value := attachment.part_max_durability if durability < 0.0 else clampf(durability, 0.0, attachment.part_max_durability)
		state.part_durability[attachment.slot_id] = value
	clear_cache()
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
	clear_cache()
	return removed


static func _collect_uninstall(state: WeaponState, att: AttachmentData, out: Array[AttachmentData]) -> void:
	out.append(att)
	for child in get_children(state, att.id):
		_collect_uninstall(state, child, out)


static func uninstall(state: WeaponState, slot_id: String, parent_id: String = "") -> AttachmentData:
	var removed := uninstall_group(state, slot_id, parent_id)
	return removed[0] if not removed.is_empty() else null


# ==================== 部件耐久 / 卡壳 ====================
static func get_part_in_slot(state: WeaponState, slot_id: String) -> AttachmentData:
	var att := get_installed_in_slot(state, slot_id)
	if att == null or att.part_max_durability <= 0.0:
		return null
	return att


static func barrel_part(state: WeaponState) -> AttachmentData:
	return get_part_in_slot(state, "barrel")


static func action_part(state: WeaponState) -> AttachmentData:
	return get_part_in_slot(state, "action")


static func barrel_max_durability(data: WeaponData, state: WeaponState) -> float:
	var part := barrel_part(state)
	if part != null:
		return part.part_max_durability
	return WeaponTierService.max_barrel(data, state)


static func barrel_durability(data: WeaponData, state: WeaponState) -> float:
	var part := barrel_part(state)
	if part != null:
		return float(state.part_durability.get("barrel", part.part_max_durability))
	return state.current_durability if state != null else (data.max_durability if data != null else 0.0)


static func barrel_spread_multiplier(data: WeaponData, state: WeaponState) -> float:
	if data == null:
		return 1.0
	var max_dur := barrel_max_durability(data, state)
	if max_dur <= 0.0:
		return 1.0
	return data.get_durability_spread_multiplier_ratio(barrel_durability(data, state) / max_dur)


static func action_max_durability(data: WeaponData, state: WeaponState) -> float:
	if data == null or not data.action_durability_enabled():
		return 0.0
	var part := action_part(state)
	if part != null:
		return part.part_max_durability
	return WeaponTierService.max_action(data, state)


static func action_durability(data: WeaponData, state: WeaponState) -> float:
	if data == null or not data.action_durability_enabled():
		return 0.0
	var part := action_part(state)
	if part != null:
		return float(state.part_durability.get("action", part.part_max_durability))
	return state.action_current(data) if state != null else data.action_max_durability


# 预留：实际卡壳概率（目前只展示，不触发）
static func jam_chance(data: WeaponData, state: WeaponState) -> float:
	if data == null or not data.action_durability_enabled():
		return 0.0
	var max_dur := action_max_durability(data, state)
	if max_dur <= 0.0:
		return 0.0
	var ratio := clampf(action_durability(data, state) / max_dur, 0.0, 1.0)
	var part := action_part(state)
	var threshold := clampf(data.jam_threshold + (part.jam_threshold_delta if part != null else 0.0), 0.001, 1.0)
	var max_chance := clampf(data.jam_chance + (part.jam_chance_delta if part != null else 0.0), 0.0, 1.0)
	if ratio >= threshold:
		return 0.0
	return lerpf(0.0, max_chance, (threshold - ratio) / threshold) * WeaponTierService.jam_mult(state.tier)


# 拆下部件时取走剩余耐久（UI 写回物品）
static func take_part_durability(state: WeaponState, slot_id: String) -> float:
	if state == null or not state.part_durability.has(slot_id):
		return -1.0
	var value := float(state.part_durability[slot_id])
	state.part_durability.erase(slot_id)
	return value

# ==================== 类别标签 / 栏位资格 ====================
# 早期设计（《武器标签、技能与换弹动画》《物品与武器TRES》）：标签即武器类别，
# 配件 granted_tags 可以改类别，也就改栏位归属。这里统一算「有效类别」。
const CLASS_TAGS := [
	"pistol", "revolver", "machine_pistol", "smg", "carbine", "rifle",
	"automatic_rifle", "semi_auto_rifle", "bolt_action_rifle", "dmr",
	"sniper_rifle", "lmg", "shotgun", "melee",
]
const LONG_TAGS := ["rifle", "carbine", "smg", "automatic_rifle", "semi_auto_rifle", "bolt_action_rifle", "dmr", "sniper_rifle", "lmg"]
const PISTOL_TAGS := ["pistol", "手枪", "revolver", "machine_pistol"]


static func class_tags(data: WeaponData, state: WeaponState = null) -> Array[String]:
	var out: Array[String] = []
	if data == null:
		return out
	for tag in get_effective_tags(data, state):
		if CLASS_TAGS.has(tag) and not out.has(tag):
			out.append(tag)
	return out


# 有效栏位资格：优先看有效标签，基础 weapon_class 作为兜底
static func can_equip_to_slot(data: WeaponData, index: int, state: WeaponState = null) -> bool:
	if data == null:
		return false
	if data.is_tool():
		return data.can_equip_to_slot(index)
	if index < 0 or index > 3:
		return false
	var eff := get_effective_tags(data, state)
	match index:
		0, 1:
			if data.weapon_class == WeaponData.WeaponClass.LONG:
				return true
			for tag in LONG_TAGS:
				if eff.has(tag):
					return true
			return false
		2:
			for tag in PISTOL_TAGS:
				if eff.has(tag):
					return true
			return false
		3:
			return data.is_melee()
	return false


static func class_label(data: WeaponData, state: WeaponState = null) -> String:
	if data == null:
		return ""
	if state == null:
		return data.get_class_label()
	var labels: Array[String] = []
	for tag in class_tags(data, state):
		var skill := ContentRegistry.get_skill(tag)
		var label := skill.display_name if skill != null and skill.display_name != "" else _tag_fallback(tag)
		if not labels.has(label):
			labels.append(label)
	if labels.is_empty():
		return data.get_class_label()
	return " / ".join(labels)


static func _tag_fallback(tag: String) -> String:
	match tag:
		"pistol": return "手枪"
		"revolver": return "左轮"
		"machine_pistol": return "冲锋手枪"
		"smg": return "冲锋枪"
		"carbine": return "卡宾枪"
		"rifle": return "步枪"
		"automatic_rifle": return "自动步枪"
		"semi_auto_rifle": return "半自动步枪"
		"bolt_action_rifle": return "栓动步枪"
		"dmr": return "精确射手步枪"
		"sniper_rifle": return "狙击步枪"
		"lmg": return "轻机枪"
		"shotgun": return "霰弹枪"
		"melee": return "近战"
	return tag

# ==================== 有效标签 ====================

static func get_effective_tags(data: WeaponData, state: WeaponState) -> Array[String]:
	var out: Array[String] = []
	out.assign(_stats(data, state)["tags"])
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


# 多技能叠加的核心：基础标签权重 1.0，改装标签权重 mod_tag_skill_weight（默认 0.5）。
# 同一标签只保留最高权重，避免同一标签被多个配件重复计算。
static func get_effective_tag_weights(data: WeaponData, state: WeaponState) -> Dictionary:
	var weights := {}
	if data != null:
		for tag in data.tags:
			if tag != "":
				weights[tag] = 1.0
	var mod_weight := data.mod_tag_skill_weight if data != null else 0.5
	for att in get_installed(state):
		for tag in att.granted_tags:
			if tag == "":
				continue
			if not weights.has(tag):
				weights[tag] = mod_weight
	return weights


# ==================== 属性修正 ====================

static func _cache_key(data: WeaponData, state: WeaponState) -> String:
	var weapon_id := data.get_instance_id() if data != null else 0
	var atts := str(state.installed_attachments) if state != null else "[]"
	var mode := str(state.fire_mode) if state != null else "-1"
	return "%d|%s|%s" % [weapon_id, atts, mode]


# 一次算完所有有效属性；同 key 的重复查询直接命中缓存
static func _stats(data: WeaponData, state: WeaponState) -> Dictionary:
	var key := _cache_key(data, state)
	var cached: Dictionary = _stats_cache.get(key, {})
	if not cached.is_empty():
		return cached
	if _stats_cache.size() >= STATS_CACHE_LIMIT:
		_stats_cache.clear()

	var installed := get_installed(state)

	var tags: Array[String] = []
	if data != null:
		for tag in data.tags:
			if tag != "" and not tags.has(tag):
				tags.append(tag)
	for att in installed:
		for tag in att.granted_tags:
			if tag != "" and not tags.has(tag):
				tags.append(tag)
	# 配件可以替换类别标签：移除优先（多个配件冲突时也保持移除）
	var removed_tags: Array[String] = []
	for att in installed:
		for tag in att.removed_tags:
			if tag != "" and not removed_tags.has(tag):
				removed_tags.append(tag)
	for tag in removed_tags:
		tags.erase(tag)

	var ergonomics := data.ergonomics if data != null else 50.0
	var spread := data.spread_angle if data != null else 0.0
	var spread_mult := 1.0
	var pitch := data.recoil_pitch if data != null else 1.8
	var yaw := data.recoil_yaw if data != null else 0.4
	var recovery := data.recoil_recovery if data != null else 9.0
	var fire_rate := data.fire_rate if data != null else 0.15
	var capacity := data.max_ammo if data != null else 30
	var aim_fov := data.aim_fov if data != null else 50.0
	var weight := data.weight if data != null else 0.0
	var mode := WeaponData.FireMode.AUTO if data != null and data.auto_fire else WeaponData.FireMode.SEMI
	if data != null and state != null and state.fire_mode >= 0:
		mode = clampi(state.fire_mode, WeaponData.FireMode.SEMI, WeaponData.FireMode.DOUBLE)
	var forced := false

	for att in installed:
		ergonomics += att.ergonomics_delta
		spread += att.spread_delta
		spread_mult *= att.spread_mult
		pitch *= att.recoil_pitch_mult
		yaw *= att.recoil_yaw_mult
		recovery *= att.recoil_recovery_mult
		fire_rate *= att.fire_rate_mult
		capacity += att.magazine_ammo_bonus
		if att.aim_fov_override > 0.0:
			aim_fov = minf(aim_fov, att.aim_fov_override)
		weight += att.weight_delta
		if data != null:
			if att.fire_mode_override == AttachmentData.FireModeOverride.FULL_AUTO:
				mode = WeaponData.FireMode.AUTO
				forced = true
			elif att.fire_mode_override == AttachmentData.FireModeOverride.SEMI:
				mode = WeaponData.FireMode.SEMI
				forced = true

	# 数据没开放的模式回退到单发；改件强制覆盖不受此限制
	if data != null and not forced:
		if mode == WeaponData.FireMode.DOUBLE and not data.can_toggle_single_double:
			mode = WeaponData.FireMode.SEMI
		elif mode == WeaponData.FireMode.AUTO and not (data.auto_fire or data.can_toggle_single_auto):
			mode = WeaponData.FireMode.SEMI

	var stats := {
		"tags": tags,
		"ergonomics": clampf(ergonomics, 0.0, 100.0),
		"spread": maxf(spread, 0.0) * maxf(spread_mult, 0.0),
		"recoil": {"pitch": pitch, "yaw": yaw, "recovery": recovery},
		"fire_rate": maxf(fire_rate, 0.01),
		"fire_mode": mode,
		"mag_capacity": maxi(capacity, 1),
		"aim_fov": clampf(aim_fov, 5.0, 179.0),
		"weight": maxf(weight, 0.0),
	}
	_stats_cache[key] = stats
	return stats


static func get_effective_ergonomics(data: WeaponData, state: WeaponState) -> float:
	return float(_stats(data, state)["ergonomics"])


# 有效散布（度）：武器基础值 + 各配件 spread_delta，再乘各配件 spread_mult
static func get_effective_spread(data: WeaponData, state: WeaponState) -> float:
	return float(_stats(data, state)["spread"])


static func get_effective_recoil(data: WeaponData, state: WeaponState) -> Dictionary:
	return (_stats(data, state)["recoil"] as Dictionary).duplicate()


static func get_effective_fire_rate(data: WeaponData, state: WeaponState) -> float:
	return float(_stats(data, state)["fire_rate"])


# 射击模式：武器/存档模式 + 改件覆盖；双击发仅当武器允许时有效
static func get_effective_fire_mode(data: WeaponData, state: WeaponState) -> int:
	return int(_stats(data, state)["fire_mode"])


static func get_fire_mode_display_name(data: WeaponData, state: WeaponState) -> String:
	match get_effective_fire_mode(data, state):
		WeaponData.FireMode.AUTO:
			return "全自动"
		WeaponData.FireMode.DOUBLE:
			return "双击发"
		_:
			return "半自动"


# 连发权：改件覆盖 > 武器 .tres 的 auto_fire；兼容旧调用
static func get_effective_auto_fire(data: WeaponData, state: WeaponState) -> bool:
	return get_effective_fire_mode(data, state) == WeaponData.FireMode.AUTO


static func get_effective_mag_capacity(data: WeaponData, state: WeaponState) -> int:
	return int(_stats(data, state)["mag_capacity"])


# 瞄准 FOV：配件（倍镜）可以覆盖武器默认值，取最小（最放大）的那个
static func get_effective_aim_fov(data: WeaponData, state: WeaponState) -> float:
	return float(_stats(data, state)["aim_fov"])


static func get_effective_weight(data: WeaponData, state: WeaponState) -> float:
	return float(_stats(data, state)["weight"])
