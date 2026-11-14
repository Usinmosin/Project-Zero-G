extends ItemData
class_name ToolData

# 工作站工具：制造工具 / 改枪工具 / 医疗工具。
# 工具不消耗；安装到工作台或医疗终端后一直保留，可卸下退回仓库。

enum ToolType {
	CRAFTING = 0,
	GUNSMITHING = 1,
	MEDICAL = 2,
}

@export var tool_type: ToolType = ToolType.CRAFTING


func _init() -> void:
	item_type = ItemType.TOOL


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
