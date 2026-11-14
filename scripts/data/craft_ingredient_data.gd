extends Resource
class_name CraftIngredientData

# 通用材料需求：制造 / 器官改造 / 武器改装都可以复用。
# item_id 可为短 id 或完整 id，运行时通过 ContentRegistry 解析。

@export var item_id: String = ""
@export var count: int = 1


func get_item() -> ItemData:
	return ContentRegistry.get_item(item_id)
