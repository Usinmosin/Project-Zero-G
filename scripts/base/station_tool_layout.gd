class_name StationToolLayout
extends RefCounted

# 工位工具槽配置：一个工具类型对应一个固定槽位，对号入座。
# 以后新增工具类型（例如电子、装填）时，在对应工位加一行即可，
# 面板会用同一套 UI 自动生成槽位，不需要改面板代码。

const WORKBENCH: Array[Dictionary] = [
	{"type": "crafting", "label": "制造工具"},
	{"type": "gunsmithing", "label": "改枪工具"},
]

const MEDICAL: Array[Dictionary] = [
	{"type": "medical", "label": "医疗工具"},
]


static func slots_for(station_id: String) -> Array[Dictionary]:
	match station_id:
		"medical":
			return MEDICAL
		_:
			return WORKBENCH
