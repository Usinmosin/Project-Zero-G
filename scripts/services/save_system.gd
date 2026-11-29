extends Node

# SaveSystem：把 Profile 序列化成 JSON 写盘，支持多槽位。
# 只存 item_id，读档时通过 ContentRegistry 查回 ItemData（静态资源不重复存）。
# 新存档写完整 id（core:pistol_m9）；旧存档的短 id 通过别名解析继续可读。

const PROFILE_PATH_TEMPLATE := "user://profile_%d.json"
const CAMPAIGN_PATH_TEMPLATE := "user://campaign_%d.json"


func get_save_path(slot: int) -> String:
	return PROFILE_PATH_TEMPLATE % slot


func get_campaign_path(slot: int) -> String:
	return CAMPAIGN_PATH_TEMPLATE % slot


# 保存：增加 slot 参数，默认存 0 号位
func save(profile: Profile, slot: int = 0) -> bool:
	if profile == null:
		push_error("SaveSystem: profile 为空，无法保存")
		return false
	var path := get_save_path(slot)
	var data := _serialize_profile(profile)
	# 写盘前留一份上一次的备份，误操作/坏档时可以手动恢复
	if FileAccess.file_exists(path):
		var old_text := FileAccess.get_file_as_string(path)
		var backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if backup != null:
			backup.store_string(old_text)
			backup.close()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: 无法写入 " + path)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	print("[存档] 成功保存到槽位 ", slot)
	return true


# 读取：增加 slot 参数
func load_profile(slot: int = 0) -> Profile:
	var path := get_save_path(slot)
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SaveSystem: 无法读取 " + path)
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: 存档格式错误")
		return null
	return _deserialize_profile(parsed)


# 检查某个槽位是否有存档
func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_save_path(slot))


# ==================== 战役状态（回合/区域/效果/理赔）====================

func has_campaign(slot: int) -> bool:
	return FileAccess.file_exists(get_campaign_path(slot))


func save_campaign(campaign: CampaignState, slot: int = 0) -> bool:
	if campaign == null:
		push_error("SaveSystem: campaign 为空，无法保存")
		return false
	var path := get_campaign_path(slot)
	var data := {
		"version": 1,
		"turn": campaign.turn,
		"areas": campaign.areas.duplicate(true),
		"player_effects": campaign.player_effects.duplicate(true),
		"insurance_claims": campaign.insurance_claims.duplicate(true),
		"log": campaign.log.duplicate(true),
	}
	if FileAccess.file_exists(path):
		var old_text := FileAccess.get_file_as_string(path)
		var backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if backup != null:
			backup.store_string(old_text)
			backup.close()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: 无法写入 " + path)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func load_campaign(slot: int = 0) -> CampaignState:
	var path := get_campaign_path(slot)
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: campaign 存档格式错误")
		return null

	var campaign := CampaignState.new()
	campaign.turn = maxi(int(parsed.get("turn", 1)), 1)
	var areas = parsed.get("areas", {})
	if typeof(areas) == TYPE_DICTIONARY:
		campaign.areas = areas.duplicate(true)
	for entry in parsed.get("player_effects", []):
		if typeof(entry) == TYPE_DICTIONARY:
			campaign.player_effects.append(entry.duplicate(true))
	for entry in parsed.get("insurance_claims", []):
		if typeof(entry) == TYPE_DICTIONARY:
			campaign.insurance_claims.append(entry.duplicate(true))
	for entry in parsed.get("log", []):
		if typeof(entry) == TYPE_DICTIONARY:
			campaign.log.append(entry.duplicate(true))
	return campaign


func delete_campaign(slot: int = 0) -> void:
	var path := get_campaign_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))


# 给 TurnService / InsuranceService 用的公开序列化入口
func serialize_stack(stack: ItemStack) -> Dictionary:
	return _serialize_stack(stack)


func deserialize_stack(data: Dictionary) -> ItemStack:
	return _deserialize_stack(data)


# ==================== 序列化 ====================

func _serialize_profile(p: Profile) -> Dictionary:
	return {
		"version": p.version,
		"stash": _serialize_stacks(p.stash, false),
		"equipped_weapons": _serialize_stacks(p.equipped_weapons, true),
		"backpack": _serialize_stacks(p.backpack, false),
		"equipment": _serialize_equipment(p.equipment),
		"skills": p.skills.duplicate(true),
		"body_modifications": p.body_modifications.duplicate(),
		"bionic_power_kj": p.bionic_power_kj,
		"blacked_parts": p.blacked_parts.duplicate(),
		"known_recipes": p.known_recipes.duplicate(),
		"workbench_tools": p.workbench_tools.duplicate(true),
		"station_tools": _station_tools_for_save(p.station_tools),
		"workbench_tier": p.workbench_tier,
		"medical_tool": p.medical_tool,
		"npc_affinity": p.npc_affinity.duplicate(true),
		"dialogue_flags": p.dialogue_flags.duplicate(true),
		"unlocked_maps": p.unlocked_maps.duplicate(),
		"currency": p.currency,
		"death_drop_mode": p.death_drop_mode,
		"difficulty": p.get_difficulty().to_dict(),
		"stats": p.stats.duplicate(true),
		"quick_items": p.quick_items.duplicate(),
		"active_tasks": p.active_tasks.duplicate(),
		"completed_tasks": p.completed_tasks.duplicate(),
		"task_progress": p.task_progress.duplicate(true),
	}


func _serialize_stacks(stacks: Array, allow_null: bool) -> Array:
	var out: Array = []
	for s in stacks:
		# 空堆 / 非法堆不落盘；武器槽用 null 占位保持索引
		if s == null or s.item == null or s.count <= 0:
			if allow_null:
				out.append(null)
			continue
		out.append(_serialize_stack(s))
	return out


func _serialize_stack(s: ItemStack) -> Dictionary:
	if s == null or s.item == null or s.count <= 0:
		return {}
	var d := {"item_id": ContentRegistry.canonical_id_for_item(s.item), "count": s.count}
	if s.durability >= 0.0:
		d["durability"] = s.durability
	if s.weapon_state != null:
		d["weapon_state"] = s.weapon_state.to_dict()
		d["weapon_state"]["loaded_ammo_id"] = ContentRegistry.canonical_id(str(d["weapon_state"]["loaded_ammo_id"]))
	if not s.contents.is_empty():
		var inner: Array = []
		for child in s.contents:
			if child != null and child.item != null and child.count > 0:
				inner.append(_serialize_stack(child))
		d["contents"] = inner
	return d


func _serialize_equipment(equipment: Dictionary) -> Dictionary:
	var out := {}
	if typeof(equipment) != TYPE_DICTIONARY:
		return out
	for slot_id in equipment:
		var stack = equipment[slot_id]
		if stack is ItemStack and stack.item != null and stack.count > 0:
			out[str(slot_id)] = _serialize_stack(stack)
	return out


# 工具架 v2：{"workbench": [tool_id...], "medical": [tool_id...]}
# 只保留源字典里实际存在的站点，缺站点时不凭空造键 —— 好让 GameState._ensure_profile_sane()
# 仍能识别“旧档没有 station_tools”，用 workbench_tools / medical_tool 迁移，避免旧档丢工具。
func _normalize_station_tools(tools) -> Dictionary:
	var out := {}
	if typeof(tools) != TYPE_DICTIONARY:
		return out
	for key in ["workbench", "medical"]:
		if not tools.has(key):
			continue
		var list: Array[String] = []
		var ids = tools.get(key, [])
		if typeof(ids) == TYPE_ARRAY:
			for id in ids:
				var tool_id := str(id)
				if tool_id != "" and not list.has(tool_id):
					list.append(tool_id)
		out[key] = list
	return out


# 写盘时两个站点都写，保证新存档是权威来源，不依赖旧字段迁移。
func _station_tools_for_save(tools) -> Dictionary:
	var out := _normalize_station_tools(tools)
	for key in ["workbench", "medical"]:
		if not out.has(key):
			out[key] = []
	return out


# ==================== 反序列化 ====================

func _deserialize_profile(d: Dictionary) -> Profile:
	var p := Profile.new()
	p.version = int(d.get("version", Profile.VERSION))
	p.stash = _deserialize_stacks(d.get("stash", []), false)
	p.equipped_weapons = _deserialize_stacks(d.get("equipped_weapons", [null, null, null, null]), true)

	# 保证 4 槽位（0/1 长枪，2 手枪，3 近战）
	while p.equipped_weapons.size() < 4:
		p.equipped_weapons.append(null)

	p.backpack = _deserialize_stacks(d.get("backpack", []), false)
	p.equipment = _deserialize_equipment(d.get("equipment", {}))

	var skills = d.get("skills", {})
	p.skills = skills if typeof(skills) == TYPE_DICTIONARY else {}

	var body_mods: Array[String] = []
	for id in d.get("body_modifications", []):
		body_mods.append(str(id))
	p.body_modifications = body_mods
	p.bionic_power_kj = float(d.get("bionic_power_kj", 50.0))

	var blacked: Array[String] = []
	for id in d.get("blacked_parts", []):
		blacked.append(str(id))
	p.blacked_parts = blacked

	var known: Array[String] = []
	for id in d.get("known_recipes", []):
		known.append(str(id))
	p.known_recipes = known

	var tools = d.get("workbench_tools", {})
	if typeof(tools) == TYPE_DICTIONARY:
		p.workbench_tools = tools.duplicate(true)
	p.medical_tool = str(d.get("medical_tool", ""))
	p.station_tools = _normalize_station_tools(d.get("station_tools", {}))
	p.workbench_tier = clampi(int(d.get("workbench_tier", 1)), 1, 3)

	var affinity = d.get("npc_affinity", {})
	if typeof(affinity) == TYPE_DICTIONARY:
		for npc_id in affinity:
			p.npc_affinity[str(npc_id)] = int(affinity[npc_id])

	var dflags = d.get("dialogue_flags", {})
	if typeof(dflags) == TYPE_DICTIONARY:
		for npc_id in dflags:
			if typeof(dflags[npc_id]) == TYPE_DICTIONARY:
				p.dialogue_flags[str(npc_id)] = dflags[npc_id].duplicate(true)

	# 类型化数组转换：普通 Array -> Array[String]
	var maps: Array[String] = []
	for m in d.get("unlocked_maps", []):
		maps.append(str(m))
	p.unlocked_maps = maps

	p.currency = int(d.get("currency", 0))
	p.death_drop_mode = int(d.get("death_drop_mode", 0))
	var diff = d.get("difficulty", {})
	p.difficulty = DifficultySettings.new()
	if typeof(diff) == TYPE_DICTIONARY:
		p.difficulty.from_dict(diff)

	var stats = d.get("stats", {})
	if typeof(stats) != TYPE_DICTIONARY:
		stats = {}
	p.stats = {
		"raids": int(stats.get("raids", 0)),
		"extractions": int(stats.get("extractions", 0)),
		"kills": int(stats.get("kills", 0)),
	}
	var quick: Array[String] = []
	for id in d.get("quick_items", []):
		quick.append(str(id))
	while quick.size() < 10:
		quick.append("")
	if quick.size() > 10:
		quick.resize(10)
	p.quick_items = quick
	var active: Array[String] = []
	for id in d.get("active_tasks", []):
		active.append(str(id))
	p.active_tasks = active
	var completed: Array[String] = []
	for id in d.get("completed_tasks", []):
		completed.append(str(id))
	p.completed_tasks = completed
	var progress = d.get("task_progress", {})
	if typeof(progress) == TYPE_DICTIONARY:
		for task_id in progress:
			if typeof(progress[task_id]) == TYPE_DICTIONARY:
				p.task_progress[str(task_id)] = progress[task_id].duplicate(true)
	# v3 -> v4：武器耐久上限从 100 提到 1000，旧存档的当前耐久同步放大 10 倍
	if p.version < 4:
		_migrate_weapon_durability(p)
		p.version = Profile.VERSION
	elif p.version < Profile.VERSION:
		p.version = Profile.VERSION
	return p


func _migrate_weapon_durability(profile: Profile) -> void:
	var stacks: Array = []
	stacks.append_array(profile.stash)
	stacks.append_array(profile.backpack)
	stacks.append_array(profile.equipped_weapons)
	for stack in profile.equipment.values():
		stacks.append(stack)
	for stack in stacks:
		if stack == null or stack.weapon_state == null or stack.item == null:
			continue
		var weapon := stack.item as WeaponData
		if weapon == null:
			continue
		stack.weapon_state.current_durability = clampf(
			stack.weapon_state.current_durability * 10.0, 0.0, weapon.max_durability
		)


func _deserialize_equipment(data) -> Dictionary:
	var out := {}
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for slot_id in data:
		var raw = data[slot_id]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var s := _deserialize_stack(raw)
		if s != null:
			out[str(slot_id)] = s
	return out


# 先用普通 Array 收集，最后 assign 转成类型化数组
func _deserialize_stacks(arr: Array, allow_null: bool) -> Array[ItemStack]:
	var tmp: Array = []
	for e in arr:
		if e == null:
			if allow_null:
				tmp.append(null)
			continue
		if typeof(e) != TYPE_DICTIONARY or e.is_empty():
			if allow_null:
				tmp.append(null)
			continue
		var s := _deserialize_stack(e)
		if s != null and s.count > 0:
			tmp.append(s)
		elif allow_null:
			tmp.append(null)

	var out: Array[ItemStack] = []
	out.assign(tmp)
	return out


func _deserialize_stack(d: Dictionary) -> ItemStack:
	var item_id: String = d.get("item_id", "")
	if item_id == "":
		return null
	var item: ItemData = ContentRegistry.get_item(item_id)
	if item == null:
		push_warning("SaveSystem: 未知 item_id = " + item_id)
		return null
	var s := ItemStack.new()
	s.item = item
	s.count = int(d.get("count", 1))
	if s.count <= 0:
		return null
	s.durability = float(d.get("durability", -1.0))
	if d.has("weapon_state") and typeof(d["weapon_state"]) == TYPE_DICTIONARY:
		var ws := WeaponState.new()
		ws.from_dict(d["weapon_state"])
		ws.loaded_ammo_id = ContentRegistry.canonical_id(ws.loaded_ammo_id)
		s.weapon_state = ws
	if d.has("contents") and typeof(d["contents"]) == TYPE_ARRAY:
		for entry in d["contents"]:
			if typeof(entry) != TYPE_DICTIONARY or entry.is_empty():
				continue
			var child := _deserialize_stack(entry)
			if child != null and child.count > 0:
				s.contents.append(child)
	return s
