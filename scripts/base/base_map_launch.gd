class_name BaseMapLaunch
extends RefCounted

# 基地地图选择与出击。


static func load_maps(p) -> void:
	p._maps.clear()
	p._maps.assign(ContentRegistry.all_maps())
	if p._maps.is_empty():
		push_error("Base: ContentRegistry 没有注册任何地图")
		return
	refresh_map_list(p)


static func refresh_map_list(p) -> void:
	p._map_list.clear()
	var first_unlocked := -1
	for i in range(p._maps.size()):
		var map: MapData = p._maps[i]
		var unlocked := is_map_unlocked(p, map)
		var text: String = map.display_name
		if not unlocked:
			text += "（未解锁：需要总等级 %d）" % map.min_level
		p._map_list.add_item(text)
		p._map_list.set_item_disabled(i, not unlocked)
		if unlocked and first_unlocked == -1:
			first_unlocked = i

	if first_unlocked == -1:
		p._selected_map = null
		return
	p._map_list.select(first_unlocked)
	p._selected_map = p._maps[first_unlocked]


static func is_map_unlocked(p, map: MapData) -> bool:
	# 地图开放只由 min_level 决定；unlocked_maps 保留为旧档兼容字段，不再作为硬白名单
	return p._total_level() >= map.min_level


static func on_map_selected(p, index: int) -> void:
	if index < 0 or index >= p._maps.size():
		return
	p._selected_map = p._maps[index]
	refresh_map_info(p)


static func refresh_map_info(p) -> void:
	if p._selected_map == null:
		p._map_info.text = "请选择一张地图。"
		p._launch_button.disabled = true
		return
	p._launch_button.disabled = false
	var area := TurnService.get_area(p._selected_map.id)
	var enemy_range := TurnService.get_enemy_count_range(p._selected_map)
	p._map_info.text = "%s\n时限 %d 分钟 · 敌人 %d ~ %d 个\n%s：补给 %.0f · 警戒 %.0f\n撤离点需停留 %.0f 秒" % [
		p._selected_map.display_name,
		int(p._selected_map.raid_time_limit / 60.0),
		enemy_range.x,
		enemy_range.y,
		str(area.get("label", "区域")),
		float(area.get("supply", 0.0)),
		float(area.get("pressure", 0.0)),
		p._selected_map.extraction_hold_time,
	]


static func launch(p) -> void:
	if p._selected_map == null:
		p._set_status("请先选择一张地图。")
		return
	if p._selected_map.scene == null:
		p._set_status("地图 %s 还没有绑定场景。" % p._selected_map.display_name)
		return
	if not has_equipped_weapon():
		push_warning("Base: 未装备武器，仍允许出击（进入后自行拾取/搜刮）")

	# 保险按当前栏位报价/扣费；出击失败会退回
	GameState.active_save_slot = p._active_slot
	if not TurnService.begin_insurance_policy(GameState.profile):
		p._set_status("资金不足，无法支付本次保险费用。")
		return

	# 出击前先落盘，begin_raid 还会再写一次“进图备份”
	if not p._flush_save():
		TurnService.cancel_insurance_policy(true)
		SaveSystem.save(GameState.profile, p._active_slot)
		push_warning("Base: 出击前写盘失败，将只依赖进图备份")
	if not GameState.begin_raid(p._selected_map, p._active_slot):
		TurnService.cancel_insurance_policy(true)
		SaveSystem.save(GameState.profile, p._active_slot)
		p._set_status("出击失败：无法建立行动快照。")
		return

	p._set_status("正在进入 %s ..." % p._selected_map.display_name)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	SceneManager.change_scene(p._selected_map.scene.resource_path)


static func has_equipped_weapon() -> bool:
	for stack in GameState.profile.equipped_weapons:
		if stack != null and stack.item != null:
			return true
	return false
