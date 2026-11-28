class_name DialogueService

# 模块化对话服务：读 data/dialogues/<npc_id>.tres，执行条件/好感度/旗标/效果。
# UI 只负责显示，玩法扩展加到 effects 里即可。

const DIALOGUE_DIR := "res://data/dialogues/"

static var _cache: Dictionary = {}


static func load_for_npc(npc_id: String) -> DialogueData:
	if npc_id == "":
		return null
	if _cache.has(npc_id):
		return _cache[npc_id]
	var path := DIALOGUE_DIR + npc_id + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var data := ResourceLoader.load(path) as DialogueData
	if data != null:
		_cache[npc_id] = data
	return data


static func all_dialogue_ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(DIALOGUE_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".tres"):
			out.append(f.get_basename())
	return out


static func start_node(data: DialogueData) -> String:
	if data == null:
		return ""
	if data.start_node_id != "" and data.node(data.start_node_id) != null:
		return data.start_node_id
	return data.nodes[0].id if not data.nodes.is_empty() else ""


static func node(data: DialogueData, node_id: String) -> DialogueNodeData:
	return data.node(node_id) if data != null else null


static func choices_for(data: DialogueData, node_data: DialogueNodeData, profile: Profile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if data == null or node_data == null or profile == null:
		return out
	for choice in node_data.choices:
		if choice == null:
			continue
		var available := is_available(data.npc_id, choice, profile)
		out.append({
			"choice": choice,
			"available": available,
			"hint": choice_hint(data.npc_id, choice, profile),
		})
	return out


static func is_available(npc_id: String, choice: DialogueChoiceData, profile: Profile) -> bool:
	if choice == null or profile == null:
		return false
	var affinity := GameState.get_npc_affinity(npc_id)
	if affinity < choice.min_affinity or affinity > choice.max_affinity:
		return false
	if choice.once and has_flag(npc_id, choice_flag(npc_id, choice), profile):
		return false
	return true


static func choice_hint(npc_id: String, choice: DialogueChoiceData, profile: Profile) -> String:
	if choice == null:
		return ""
	var affinity := GameState.get_npc_affinity(npc_id)
	if affinity < choice.min_affinity:
		return "需要好感度 %d" % choice.min_affinity
	if affinity > choice.max_affinity:
		return "好感度太高，无法选"
	if choice.once and has_flag(npc_id, choice_flag(npc_id, choice), profile):
		return "已经聊过"
	return choice.hint


static func apply_choice(data: DialogueData, choice: DialogueChoiceData, profile: Profile) -> Dictionary:
	var result := {"next_id": "", "messages": []}
	if data == null or choice == null or profile == null:
		return result

	var affinity_delta := int(choice.affinity_delta)
	if affinity_delta != 0:
		var before := GameState.get_npc_affinity(data.npc_id)
		var after := GameState.add_npc_affinity(data.npc_id, affinity_delta)
		if after != before:
			result["messages"].append("好感度 %+d（%d）" % [after - before, after])

	if choice.once:
		set_flag(data.npc_id, choice_flag(data.npc_id, choice), profile)

	if not choice.effects.is_empty():
		_apply_effects(data.npc_id, choice.effects, profile, result["messages"])

	result["next_id"] = choice.next_id
	return result


static func _apply_effects(npc_id: String, effects: Dictionary, profile: Profile, messages: Array) -> void:
	if effects.has("affinity"):
		var delta := int(effects["affinity"])
		if delta != 0:
			var before := GameState.get_npc_affinity(npc_id)
			var after := GameState.add_npc_affinity(npc_id, delta)
			if after != before:
				messages.append("好感度 %+d（%d）" % [after - before, after])

	if effects.has("set_flag"):
		var flags = effects["set_flag"]
		if typeof(flags) == TYPE_ARRAY:
			for f in flags:
				set_flag(npc_id, str(f), profile)
		else:
			set_flag(npc_id, str(flags), profile)

	if effects.has("give_item"):
		var item_id := str(effects["give_item"])
		var count := maxi(int(effects.get("give_count", 1)), 1)
		var item := ContentRegistry.get_item(item_id)
		if item != null:
			_give_item(item, count, profile)
			messages.append("获得 %s ×%d" % [item.display_name, count])

	if effects.has("unlock_map"):
		var map_id := str(effects["unlock_map"])
		if map_id != "" and not profile.unlocked_maps.has(map_id):
			profile.unlocked_maps.append(map_id)
			messages.append("解锁地图：%s" % map_id)

	if effects.has("currency"):
		var amount := int(effects["currency"])
		profile.currency = int(profile.currency) + amount
		if amount != 0:
			messages.append("资金 %+d" % amount)

	if effects.has("flag"):
		set_flag(npc_id, str(effects["flag"]), profile)


static func choice_flag(npc_id: String, choice: DialogueChoiceData) -> String:
	if choice.flag != "":
		return choice.flag
	return "once:" + choice.text.strip_edges()


static func flag_key(npc_id: String, flag: String) -> String:
	return npc_id + ":" + flag


static func has_flag(npc_id: String, flag: String, profile: Profile) -> bool:
	if profile == null:
		return false
	var npc_flags = profile.dialogue_flags.get(npc_id, {})
	return typeof(npc_flags) == TYPE_DICTIONARY and bool(npc_flags.get(flag, false))


static func set_flag(npc_id: String, flag: String, profile: Profile) -> void:
	if profile == null or flag == "":
		return
	if typeof(profile.dialogue_flags) != TYPE_DICTIONARY:
		profile.dialogue_flags = {}
	var npc_flags = profile.dialogue_flags.get(npc_id, {})
	if typeof(npc_flags) != TYPE_DICTIONARY:
		npc_flags = {}
	npc_flags[flag] = true
	profile.dialogue_flags[npc_id] = npc_flags


static func _give_item(item: ItemData, count: int, profile: Profile) -> void:
	var remaining := count
	if item.max_stack > 1:
		for stack in profile.stash:
			if stack == null or stack.item == null or stack.item.id != item.id:
				continue
			var room := int(item.max_stack) - int(stack.count)
			if room <= 0:
				continue
			var moved := mini(room, remaining)
			stack.count += moved
			remaining -= moved
			if remaining <= 0:
				return
	while remaining > 0:
		var stack := ItemStack.new()
		stack.item = item
		stack.count = mini(maxi(item.max_stack, 1), remaining)
		if item is WeaponData:
			var weapon := item as WeaponData
			stack.count = 1
			stack.weapon_state = WeaponState.new()
			stack.weapon_state.magazine_ammo = weapon.max_ammo
			stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(weapon.caliber)
			stack.weapon_state.current_durability = weapon.max_durability
		profile.stash.append(stack)
		remaining -= stack.count
