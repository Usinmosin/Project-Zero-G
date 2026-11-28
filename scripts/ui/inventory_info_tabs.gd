class_name InventoryInfoTabs
extends RefCounted

# Tab 面板里的信息页：健康 / 技能 / 身体改造 / 日志。
# 纯构建函数，不持有面板状态；InventoryPanel 只负责传入容器和玩家。


static func refresh_health(box: VBoxContainer, player: Node) -> void:
	if box == null or player == null:
		return
	clear(box)
	var health: HealthComponent = player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return
	var total := Label.new()
	total.text = "总体生命  %.0f / %.0f" % [health.current_health, health.max_health]
	total.add_theme_font_size_override("font_size", 12)
	total.modulate = Color(1, 1, 1, 0.65)
	box.add_child(total)
	for part in health.get_parts_snapshot():
		box.add_child(UiSkin.build_health_part_row(part, 12, 8, 340))


static func refresh_skills(box: VBoxContainer, tree: SceneTree) -> void:
	if box == null:
		return
	clear(box)
	var data: Dictionary = {}
	var ss = tree.get_first_node_in_group("skill_system") if tree != null else null
	if ss != null and typeof(ss.skills) == TYPE_DICTIONARY:
		data = ss.skills
	elif GameState.profile != null:
		data = GameState.profile.skills
	for id in data:
		var entry = data[id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var skill := ContentRegistry.get_skill(str(id))
		var skill_name := skill.display_name if skill != null else str(id)
		var level := int(entry.get("level", 1))
		var exp := float(entry.get("exp", 0.0))
		var rank := SkillEffectService.rank_name(level)
		var label := Label.new()
		label.text = "%s    [%s]  等级 %d / 10    经验 %.0f" % [skill_name, rank, level, exp]
		label.add_theme_font_size_override("font_size", 13)
		label.modulate = _rank_color(rank)
		box.add_child(label)
		if skill != null and skill.effect_profile != null:
			var values := SkillEffectService.skill_values(str(id), level)
			var parts: Array[String] = []
			for stat in ["recoil", "spread", "sway", "ads_speed", "reload_speed", "durability", "melee_damage", "melee_speed", "melee_stamina"]:
				if not values.has(stat):
					continue
				parts.append("%s %.2f×" % [_stat_name(stat), float(values[stat])])
			if not parts.is_empty():
				var effect_label := Label.new()
				effect_label.text = "    " + "  ·  ".join(parts)
				effect_label.add_theme_font_size_override("font_size", 11)
				effect_label.modulate = Color(0.72, 0.82, 0.9, 0.85)
				box.add_child(effect_label)
			if level < 10:
				var next := SkillEffectService.skill_values(str(id), level + 1)
				var delta_parts: Array[String] = []
				for stat in ["recoil", "spread", "ads_speed", "reload_speed", "melee_damage", "melee_speed", "melee_stamina"]:
					if not values.has(stat) or not next.has(stat):
						continue
					var before := float(values[stat])
					var after := float(next[stat])
					if is_equal_approx(before, after):
						continue
					var pct := (after / maxf(before, 0.0001) - 1.0) * 100.0
					delta_parts.append("%s %+.1f%%" % [_stat_name(stat), pct])
				if not delta_parts.is_empty():
					var next_label := Label.new()
					next_label.text = "    下一级：" + "  ·  ".join(delta_parts)
					next_label.add_theme_font_size_override("font_size", 10)
					next_label.modulate = Color(0.6, 0.72, 0.8, 0.75)
					box.add_child(next_label)


static func _rank_color(rank: String) -> Color:
	match rank:
		"生疏": return Color(0.95, 0.55, 0.42)
		"入门": return Color(0.9, 0.8, 0.55)
		"熟练": return Color(0.7, 0.9, 0.72)
		_: return Color(1.0, 0.82, 0.4)


static func _stat_name(stat: String) -> String:
	match stat:
		"recoil": return "后坐力"
		"spread": return "散布"
		"sway": return "摆动"
		"ads_speed": return "开镜"
		"reload_speed": return "换弹"
		"durability": return "耐久"
		"melee_damage": return "近战伤害"
		"melee_speed": return "近战速度"
		"melee_stamina": return "近战体力"
	return stat


static func refresh_mods(box: VBoxContainer, player: Node) -> void:
	if box == null:
		return
	clear(box)
	var body_title := Label.new()
	body_title.text = "身体改造"
	body_title.add_theme_font_size_override("font_size", 15)
	box.add_child(body_title)
	var any_body := false
	if GameState.profile != null:
		for id in GameState.profile.body_modifications:
			var mod := ContentRegistry.get_item(str(id)) as BodyModifierData
			if mod == null:
				continue
			any_body = true
			var label := Label.new()
			label.text = "• %s  —  %s" % [mod.display_name, mod.description]
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", 12)
			box.add_child(label)
	if not any_body:
		var none := Label.new()
		none.text = "（未安装身体改造）"
		none.modulate = Color(1, 1, 1, 0.45)
		box.add_child(none)

	box.add_child(HSeparator.new())
	var parts_title := Label.new()
	parts_title.text = "部位类型"
	parts_title.add_theme_font_size_override("font_size", 15)
	box.add_child(parts_title)
	var health: HealthComponent = null
	if player != null:
		health = player.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		for part in health.get_parts_snapshot():
			var label := Label.new()
			var part_name := str(part.get("name", "部位"))
			var mechanical := health.is_part_mechanical(int(part.get("part", -1)))
			label.text = "%s  ·  %s" % [part_name, "机械" if mechanical else "生物"]
			label.add_theme_font_size_override("font_size", 12)
			label.modulate = Color(0.7, 0.85, 1.0) if mechanical else Color(0.9, 0.9, 0.9)
			box.add_child(label)


static func refresh_log(box: VBoxContainer) -> void:
	if box == null:
		return
	clear(box)
	for text in GameLog.entries:
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 12)
		box.add_child(label)


static func clear(box: VBoxContainer) -> void:
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
