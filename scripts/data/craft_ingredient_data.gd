extends Resource
class_name CraftIngredientData

# 通用材料需求：制造 / 器官改造 / 武器改装都可以复用。
# item_id 可为短 id 或完整 id，运行时通过 ContentRegistry 解析。

@export var item_id: String = ""
@export var count: int = 1
# 替代材料：满足其中任意一种即可（item_id 本身不用重复写）
@export var alternatives: Array[String] = []
@export var material_group: MaterialGroupData = null
@export var group_count: int = 0


func get_item() -> ItemData:
	return ContentRegistry.get_item(item_id)


# 所有可接受的物品 id：item_id 在前，替代项去重
func option_ids() -> Array[String]:
	var out: Array[String] = []
	if material_group != null:
		return material_group.member_ids()
	if item_id != "":
		out.append(item_id)
	for alt in alternatives:
		if alt != "" and not out.has(alt):
			out.append(alt)
	return out


func is_group() -> bool:
	return material_group != null and group_count > 0
