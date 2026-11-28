extends WeaponData
class_name ToolData

# 工具：既可以是工作站工具，也可以（部分）当近战武器使用。
# 品质沿用 qualities = ["cutting:2", "sewing:1"]；套件品质由组件取最高值推导。

enum ToolType {
	CRAFTING = 0,
	GUNSMITHING = 1,
	MEDICAL = 2,
}

@export var tool_type: ToolType = ToolType.CRAFTING
@export var qualities: Array[String] = []  # ["cutting:2", "sewing:1"]
@export var tool_family: StringName = &""
@export var station_tags: Array[String] = []   # 空 = 按 tool_type 回退
@export var usable_as_weapon: bool = false
@export var is_kit: bool = false
@export var kit_components: Array[String] = []

# 预留：本轮不做，但以后加耐久/电源/噪音不需要重写物品。
@export_group("预留")
@export var durability_enabled: bool = false
@export var power_source: StringName = &"none"
@export var power_drain: float = 0.0
@export var noise_db: float = 0.0


func _init() -> void:
	item_type = ItemType.TOOL
	weapon_class = WeaponClass.MELEE
	auto_fire = false


func type_id() -> String:
	match tool_type:
		ToolType.GUNSMITHING:
			return "gunsmithing"
		ToolType.MEDICAL:
			return "medical"
		_:
			return "crafting"


func type_name() -> String:
	match tool_type:
		ToolType.GUNSMITHING:
			return "改枪工具"
		ToolType.MEDICAL:
			return "医疗工具"
		_:
			return "制造工具"


func qualities_map() -> Dictionary:
	var out := {}
	_collect_qualities(self, out, 0)
	return out


func quality_level(quality_id: String) -> int:
	return int(qualities_map().get(quality_id, 0))


func qualities_text() -> String:
	var map := qualities_map()
	if map.is_empty():
		return "无品质"
	var parts: Array[String] = []
	for key in map:
		parts.append("%s:%d" % [str(key), int(map[key])])
	return "、".join(parts)


func effective_station_tags() -> Array[String]:
	if not station_tags.is_empty():
		return station_tags
	var out: Array[String] = ["workbench"]
	if tool_type == ToolType.MEDICAL:
		out = ["medical"]
	return out


func accepts_station(station_id: String) -> bool:
	return effective_station_tags().has(station_id)


func _collect_qualities(tool: ToolData, out: Dictionary, depth: int) -> void:
	if tool == null or depth > 3:
		return
	if tool.is_kit and not tool.kit_components.is_empty():
		for component_id in tool.kit_components:
			var component := ContentRegistry.get_item(str(component_id)) as ToolData
			if component != null:
				_collect_qualities(component, out, depth + 1)
		return
	for entry in tool.qualities:
		var parts := str(entry).split(":")
		if parts.size() == 2:
			var family := parts[0]
			out[family] = maxi(int(out.get(family, 0)), int(parts[1]))
