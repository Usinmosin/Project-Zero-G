extends CanvasLayer

# 物品详情二级界面：数据全部从 ItemData / 子类的 .tres 读取。

@onready var _title: Label = %Title
@onready var _type_label: Label = %TypeLabel
@onready var _stats: VBoxContainer = %Stats
@onready var _description: Label = %Description
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_close_button.pressed.connect(close)


func close() -> void:
	hide()
	UiState.remove(self)


func _unhandled_input(event: InputEvent) -> void:
	# Raid 内由 UiState 统一处理 Esc；基地内保留本地关闭
	if visible and not UiState.is_raid() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func show_item(stack: ItemStack) -> void:
	if stack == null or stack.item == null:
		return
	var item := stack.item

	_title.text = stack.get_display_name()
	if stack.count > 1:
		_title.text += "  ×%d" % stack.count
	_type_label.text = _type_name(item)

	_clear_stats()
	_add_stat("体积", "%.2f" % item.volume)
	_add_stat("重量", "%.2f kg" % item.weight)
	_add_stat("价值", "¥%d" % item.base_value)
	_add_stat("堆叠上限", str(item.max_stack))

	if item is WeaponData:
		_show_weapon(item as WeaponData, stack)
	elif item is AmmoData:
		_show_ammo(item as AmmoData)
	elif item is GearData:
		_show_gear(item as GearData, stack)
	elif item is ConsumableData:
		_show_consumable(item as ConsumableData)
	elif item is AttachmentData:
		_show_attachment(item as AttachmentData)

	_description.text = item.description if item.description != "" else "（无描述）"
	show()
	if UiState.is_raid():
		UiState.push(self)


func _show_weapon(wd: WeaponData, stack: ItemStack) -> void:
	_add_stat("武器类型", wd.get_class_label())
	_add_stat("原名", wd.display_name)
	_add_stat("口径", wd.caliber if wd.caliber != "" else "—")
	_add_stat("弹匣容量", str(wd.max_ammo))
	if wd.is_melee():
		_add_stat("近战伤害", "%.0f" % wd.melee_damage)
		_add_stat("近战范围", "%.1f 米" % wd.melee_range)
		_add_stat("攻击角度", "%.0f°" % wd.melee_arc_deg)
		_add_stat("攻击间隔", "%.2f 秒" % wd.fire_rate)
		return
	if stack.weapon_state != null:
		_add_stat("当前弹匣", "%d / %d" % [stack.weapon_state.magazine_ammo, wd.max_ammo])
		_add_stat("耐久", "%.0f / %.0f" % [stack.weapon_state.current_durability, wd.max_durability])
		var spread_mult := wd.get_durability_spread_multiplier(stack.weapon_state.current_durability)
		if spread_mult > 1.01:
			_add_stat("耐久散布", "×%.2f" % spread_mult)
		if wd.jam_chance > 0.0:
			_add_stat("卡壳率", "%.0f%%（占位）" % (wd.jam_chance * 100.0))
	_add_stat("射速", "%.1f 发/秒" % (1.0 / maxf(wd.fire_rate, 0.01)))
	_add_stat("换弹时间", "%.2f 秒" % wd.reload_time)
	_add_stat("射击模式", "全自动" if AttachmentService.get_effective_auto_fire(wd, stack.weapon_state) else "半自动")
	_add_stat("散布", "%.2f°" % wd.spread_angle)
	var pellet_count := 1
	var loaded_id: String = ""
	if stack.weapon_state != null:
		loaded_id = stack.weapon_state.preferred_ammo_id
		if loaded_id == "":
			loaded_id = stack.weapon_state.loaded_ammo_id
	if loaded_id == "":
		loaded_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	var loaded_ammo := ContentRegistry.get_item(loaded_id) as AmmoData
	if loaded_ammo != null:
		pellet_count = maxi(loaded_ammo.pellets_per_shot, 1)
	_add_stat("弹丸数", str(pellet_count))

	var ammo_id: String = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	if stack.weapon_state != null and stack.weapon_state.preferred_ammo_id != "":
		ammo_id = stack.weapon_state.preferred_ammo_id
	var ammo: AmmoData = ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo != null:
		_add_stat("单发伤害", "%.1f" % ammo.damage)
		_add_stat("弹速", "%.0f m/s" % ammo.projectile_speed)

	_add_stat("后坐力", "上抬 %.2f° / 左右 %.2f°" % [wd.recoil_pitch, wd.recoil_yaw])
	_add_stat("后坐力上限", "%.1f°" % wd.recoil_max_pitch)
	_add_stat("人机功效", "%.0f / 100" % wd.ergonomics)

	var eff_tags := AttachmentService.get_effective_tags(wd, stack.weapon_state)
	var tag_names: PackedStringArray = PackedStringArray()
	for tag in eff_tags:
		tag_names.append(_tag_display_name(tag))
	if not tag_names.is_empty():
		_add_stat("武器标签", "、".join(tag_names))

	var mod_names: PackedStringArray = PackedStringArray()
	for tag in eff_tags:
		if not wd.tags.has(tag):
			mod_names.append(_tag_display_name(tag))
	if not mod_names.is_empty():
		_add_stat("改装标签", "、".join(mod_names) + "（经验 ×%.2f）" % wd.mod_tag_exp_multiplier)

	var installed := AttachmentService.get_installed(stack.weapon_state)
	if not installed.is_empty():
		var installed_names: PackedStringArray = PackedStringArray()
		for att in installed:
			installed_names.append(att.display_name)
		_add_stat("已装配件", "、".join(installed_names))

	var enabled_slots := wd.get_enabled_mod_slots()
	if not enabled_slots.is_empty():
		for mod_slot in enabled_slots:
			var att := AttachmentService.get_installed_in_slot(stack.weapon_state, mod_slot.id)
			_add_stat("插槽·" + mod_slot.display_name, att.display_name if att != null else "空")

	if stack.weapon_state != null:
		var eff_ergo := AttachmentService.get_effective_ergonomics(wd, stack.weapon_state)
		if not is_equal_approx(eff_ergo, wd.ergonomics):
			_add_stat("改装后人机", "%.0f / 100" % eff_ergo)
		var eff_r := AttachmentService.get_effective_recoil(wd, stack.weapon_state)
		if not is_equal_approx(eff_r.pitch, wd.recoil_pitch):
			_add_stat("改装后上抬", "%.2f°" % eff_r.pitch)
		var eff_cap := AttachmentService.get_effective_mag_capacity(wd, stack.weapon_state)
		if eff_cap != wd.max_ammo:
			_add_stat("改装后弹匣", str(eff_cap))

	var all_enabled := wd.get_enabled_mod_slots()
	if all_enabled.is_empty():
		_add_stat("改装接口", "未开放")
	else:
		var names: PackedStringArray = PackedStringArray()
		for mod_slot in all_enabled:
			names.append(mod_slot.display_name)
		_add_stat("改装接口", "、".join(names))

		var locked: PackedStringArray = PackedStringArray()
		for mod_slot in wd.mod_slots:
			if mod_slot != null and not mod_slot.enabled:
				locked.append(mod_slot.display_name)
		if not locked.is_empty():
			_add_stat("锁定接口", "、".join(locked))


func _show_ammo(ammo: AmmoData) -> void:
	_add_stat("口径", ammo.caliber if ammo.caliber != "" else "—")
	_add_stat("单发伤害", "%.1f" % ammo.damage)
	_add_stat("弹速", "%.0f m/s" % ammo.projectile_speed)
	_add_stat("重力", "%.1f" % ammo.gravity)


func _show_gear(gear: GearData, stack: ItemStack) -> void:
	var slot_names := {"armor": "防弹衣", "helmet": "头盔", "hands": "手部", "legs": "腿部", "rig": "弹挂"}
	_add_stat("装备槽", slot_names.get(gear.gear_slot, gear.gear_slot))
	_add_stat("护甲值", "%.1f" % gear.armor_value)
	if gear.max_durability > 0.0:
		_add_stat("耐久", "%.0f / %.0f" % [stack.get_gear_durability(gear), gear.max_durability])
	if gear.extra_capacity > 0:
		_add_stat("额外容量", "%.1f" % gear.extra_capacity)


func _show_consumable(consumable: ConsumableData) -> void:
	_add_stat("使用效果", "恢复 %.0f 生命" % consumable.heal_amount)
	if consumable.cure_bleed:
		_add_stat("治疗", "解除流血")
	if consumable.cure_burn:
		_add_stat("治疗", "解除燃烧")
	if consumable.cure_poison:
		_add_stat("治疗", "解除中毒")
	if consumable.cure_emp:
		_add_stat("治疗", "解除 EMP")
	_add_stat("使用时间", "%.2f 秒" % consumable.use_time)
	if consumable.use_text != "":
		_add_stat("使用说明", consumable.use_text)


func _show_attachment(att: AttachmentData) -> void:
	_add_stat("改装槽", _slot_name(att.slot_id))
	if not att.granted_tags.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for tag in att.granted_tags:
			names.append(_tag_display_name(tag))
		_add_stat("附加标签", "、".join(names))
	if not is_zero_approx(att.ergonomics_delta):
		_add_stat("人机功效", "%+.0f" % att.ergonomics_delta)
	if not is_equal_approx(att.recoil_pitch_mult, 1.0):
		_add_stat("上抬倍率", "%.2f" % att.recoil_pitch_mult)
	if not is_equal_approx(att.recoil_yaw_mult, 1.0):
		_add_stat("左右倍率", "%.2f" % att.recoil_yaw_mult)
	if not is_equal_approx(att.recoil_recovery_mult, 1.0):
		_add_stat("回正倍率", "%.2f" % att.recoil_recovery_mult)
	if not is_zero_approx(att.weight_delta):
		_add_stat("重量", "%+.2f kg" % att.weight_delta)
	if att.magazine_ammo_bonus != 0:
		_add_stat("弹匣容量", "%+d" % att.magazine_ammo_bonus)
	if not is_equal_approx(att.fire_rate_mult, 1.0):
		_add_stat("射速倍率", "%.2f" % att.fire_rate_mult)


func _slot_name(id: String) -> String:
	var names := {
		"muzzle": "枪口",
		"optic": "瞄具",
		"grip": "握把",
		"magazine": "弹匣",
		"stock": "枪托",
		"fire_control": "连发组件",
	}
	return names.get(id, id)


func _tag_display_name(tag: String) -> String:
	return ContentRegistry.skill_display_name(tag)


func _add_stat(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(110, 0)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.modulate = Color(1, 1, 1, 0.55)
	row.add_child(name_label)

	var value_label := Label.new()
	value_label.text = value
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.add_theme_font_size_override("font_size", 14)
	row.add_child(value_label)
	_stats.add_child(row)


func _clear_stats() -> void:
	for child in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()


func _type_name(item: ItemData) -> String:
	match item.item_type:
		ItemData.ItemType.MATERIAL: return "材料"
		ItemData.ItemType.AMMO: return "弹药"
		ItemData.ItemType.MEDICAL: return "医疗 / 消耗品"
		ItemData.ItemType.LOOT: return "战利品"
		ItemData.ItemType.WEAPON: return "武器"
		ItemData.ItemType.GEAR: return "装备"
		ItemData.ItemType.ATTACHMENT: return "配件"
	return "物品"
