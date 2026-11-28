class_name StationToolService
extends RefCounted

# 工作站工具架：不限格数，只限制“必须是 ToolData 且 station_tags 匹配”。
# 工具架存 tool_id 数组；工具实体从仓库/背包移入，卸下时放回仓库。

const STATIONS := ["workbench", "medical"]


static func ids(profile: Profile, station_id: String) -> Array[String]:
	var out: Array[String] = []
	if profile == null:
		return out
	if typeof(profile.station_tools) == TYPE_DICTIONARY and profile.station_tools.has(station_id):
		var stored = profile.station_tools[station_id]
		if stored is Array and not stored.is_empty():
			for value in stored:
				var id := str(value)
				if id != "":
					out.append(id)
			if not out.is_empty():
				return out
	# 旧档/旧测试回退：workbench_tools / medical_tool
	if station_id == "medical":
		if profile.medical_tool != "":
			out.append(profile.medical_tool)
	else:
		for key in ["crafting", "gunsmithing"]:
			var id := str(profile.workbench_tools.get(key, ""))
			if id != "" and not out.has(id):
				out.append(id)
	return out


static func tools(profile: Profile, station_id: String) -> Array[ToolData]:
	var out: Array[ToolData] = []
	for id in ids(profile, station_id):
		var tool := ContentRegistry.get_item(id) as ToolData
		if tool != null:
			out.append(tool)
	return out


static func qualities(profile: Profile, station_id: String) -> Dictionary:
	var out := {}
	for tool in tools(profile, station_id):
		for family in tool.qualities_map():
			out[family] = maxi(int(out.get(family, 0)), int(tool.qualities_map()[family]))
	return out


static func has_qualities(profile: Profile, station_id: String, required: Array[String]) -> bool:
	var current := qualities(profile, station_id)
	for req in required:
		var parts := str(req).split(":")
		if parts.size() != 2:
			continue
		if int(current.get(parts[0], 0)) < int(parts[1]):
			return false
	return true


static func has_any(profile: Profile, station_id: String) -> bool:
	return not ids(profile, station_id).is_empty()


static func can_accept(profile: Profile, station_id: String, tool: ToolData) -> bool:
	if profile == null or tool == null:
		return false
	if not tool.accepts_station(station_id):
		return false
	# 同一件工具不重复占架；多件同名工具可以由不同仓库堆分别放入。
	return not ids(profile, station_id).has(tool.id)


static func install(profile: Profile, station_id: String, tool_id: String) -> String:
	if profile == null:
		return ""
	var tool := ContentRegistry.get_item(tool_id) as ToolData
	if tool == null:
		return "这不是工具。"
	if not tool.accepts_station(station_id):
		return "该工具不能放进这个工作站。"
	if ids(profile, station_id).has(tool_id):
		return "这件工具已经在工作站里。"
	if not _take_from_storage(profile, tool_id):
		return "仓库/背包里没有这件工具（可能已装备）。"
	var arr := ids(profile, station_id)
	arr.append(tool_id)
	_set_ids(profile, station_id, arr)
	_sync_legacy(profile, station_id)
	return "已把 %s 放进工作站。" % tool.display_name


static func uninstall(profile: Profile, station_id: String, index: int) -> String:
	if profile == null:
		return ""
	var arr := ids(profile, station_id)
	if index < 0 or index >= arr.size():
		return ""
	var tool_id := arr[index]
	arr.remove_at(index)
	_set_ids(profile, station_id, arr)
	_sync_legacy(profile, station_id)
	var item := ContentRegistry.get_item(tool_id)
	if item != null:
		var stack := ItemStack.new()
		stack.item = item
		stack.count = 1
		profile.stash.append(stack)
	return "已把 %s 放回仓库。" % (item.display_name if item != null else tool_id)


static func disassemble_kit(profile: Profile, tool_id: String) -> String:
	if profile == null:
		return ""
	var tool := ContentRegistry.get_item(tool_id) as ToolData
	if tool == null or not tool.is_kit or tool.kit_components.is_empty():
		return "这不是可拆解的工具套件。"
	var removed := false
	for station_id in STATIONS:
		var arr := ids(profile, station_id)
		var index := arr.find(tool_id)
		if index >= 0:
			arr.remove_at(index)
			_set_ids(profile, station_id, arr)
			_sync_legacy(profile, station_id)
			removed = true
			break
	if not removed:
		removed = _take_from_storage(profile, tool_id)
	if not removed:
		return "仓库/工作站里没有这个套件。"
	for component_id in tool.kit_components:
		var component := ContentRegistry.get_item(str(component_id))
		if component == null:
			continue
		var stack := ItemStack.new()
		stack.item = component
		stack.count = 1
		profile.stash.append(stack)
	return "已拆解 %s，返还 %d 件组件。" % [tool.display_name, tool.kit_components.size()]


static func clear_legacy(profile: Profile) -> void:
	if profile == null:
		return
	profile.workbench_tools = {}
	profile.medical_tool = ""


static func _set_ids(profile: Profile, station_id: String, arr: Array[String]) -> void:
	if typeof(profile.station_tools) != TYPE_DICTIONARY:
		profile.station_tools = {}
	profile.station_tools[station_id] = arr


static func _sync_legacy(profile: Profile, station_id: String) -> void:
	# 只读 station_tools 的原始数组，不能走 ids() 的旧字段回退，否则清空后又被 legacy 写回。
	var raw := _raw_ids(profile, station_id)
	if station_id == "medical":
		profile.medical_tool = raw[0] if not raw.is_empty() else ""
		return
	profile.workbench_tools["crafting"] = raw[0] if not raw.is_empty() else ""
	profile.workbench_tools["gunsmithing"] = raw[0] if not raw.is_empty() else ""


static func _raw_ids(profile: Profile, station_id: String) -> Array[String]:
	var out: Array[String] = []
	if profile == null or typeof(profile.station_tools) != TYPE_DICTIONARY:
		return out
	var stored = profile.station_tools.get(station_id, [])
	if stored is Array:
		for value in stored:
			var id := str(value)
			if id != "":
				out.append(id)
	return out


static func _take_from_storage(profile: Profile, tool_id: String) -> bool:
	for list in [profile.stash, profile.backpack]:
		for i in range(list.size()):
			var stack: ItemStack = list[i]
			if stack != null and stack.item != null and stack.item.id == tool_id and stack.count > 0:
				stack.count -= 1
				if stack.count <= 0:
					list.remove_at(i)
				return true
	return false
