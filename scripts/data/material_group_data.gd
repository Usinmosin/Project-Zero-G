class_name MaterialGroupData
extends Resource

# 一组可互相替代的材料。
# members = { "steel_plate": 1, "aluminum_sheet": 1, "scrap_metal": 2 }
# 值表示“1 组需求需要多少件该材料”。

@export var id: StringName = &""
@export var display_name: String = ""
@export var tags: Array[String] = []
@export var members: Dictionary = {}


func member_ids() -> Array[String]:
	var out: Array[String] = []
	for key in members:
		var id := str(key)
		if id != "":
			out.append(id)
	return out


func cost_for(item_id: String) -> int:
	return maxi(int(members.get(item_id, 0)), 1)


func has_member(item_id: String) -> bool:
	return members.has(item_id)
