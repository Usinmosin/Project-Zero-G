class_name ItemCatalog

# 物品分类与排序：仓库 / 背包 / 局内 Tab 共用。
# 分类来自 ItemData.item_type（武器/弹药/医疗/装备/配件/材料/工具/身体改造/战利品），
# 排序支持 分类 / 名称 / 价值 / 重量 / 数量。

const CATEGORIES := [
	{"id": "all", "name": "全部"},
	{"id": "weapon", "name": "武器"},
	{"id": "ammo", "name": "弹药"},
	{"id": "medical", "name": "医疗"},
	{"id": "gear", "name": "装备"},
	{"id": "attachment", "name": "配件"},
	{"id": "material", "name": "材料"},
	{"id": "tool", "name": "工具"},
	{"id": "body_mod", "name": "改造"},
	{"id": "throwable", "name": "投掷物"},
	{"id": "loot", "name": "战利品"},
]

const SORT_MODES := [
	{"id": "category", "name": "分类"},
	{"id": "name", "name": "名称"},
	{"id": "value", "name": "价值"},
	{"id": "weight", "name": "重量"},
	{"id": "count", "name": "数量"},
]

const CATEGORY_COLORS := {
	"weapon": Color(0.72, 0.82, 1.0),
	"ammo": Color(1.0, 0.86, 0.55),
	"medical": Color(0.62, 0.92, 0.68),
	"gear": Color(1.0, 0.72, 0.55),
	"attachment": Color(0.82, 0.72, 1.0),
	"material": Color(0.8, 0.8, 0.8),
	"tool": Color(0.6, 0.9, 0.95),
	"body_mod": Color(1.0, 0.65, 0.85),
	"throwable": Color(1.0, 0.55, 0.3),
	"loot": Color(0.95, 0.85, 0.6),
}


static func category_of(item: ItemData) -> String:
	if item == null:
		return "material"
	match item.item_type:
		ItemData.ItemType.WEAPON:
			return "weapon"
		ItemData.ItemType.AMMO:
			return "ammo"
		ItemData.ItemType.MEDICAL:
			return "medical"
		ItemData.ItemType.GEAR:
			return "gear"
		ItemData.ItemType.ATTACHMENT:
			return "attachment"
		ItemData.ItemType.TOOL:
			return "tool"
		ItemData.ItemType.BODY_MOD:
			return "body_mod"
		ItemData.ItemType.THROWABLE:
			return "throwable"
		ItemData.ItemType.LOOT:
			return "loot"
	return "material"


static func category_name(id: String) -> String:
	for entry in CATEGORIES:
		if str(entry["id"]) == id:
			return str(entry["name"])
	return "其他"


static func category_rank(id: String) -> int:
	for i in range(CATEGORIES.size()):
		if str(CATEGORIES[i]["id"]) == id:
			return i
	return CATEGORIES.size()


static func category_color(id: String) -> Color:
	return CATEGORY_COLORS.get(id, Color(0.85, 0.85, 0.85))


static func sort_name(id: String) -> String:
	for entry in SORT_MODES:
		if str(entry["id"]) == id:
			return str(entry["name"])
	return "分类"


static func matches(item: ItemData, category: String) -> bool:
	return category == "" or category == "all" or category_of(item) == category


# 过滤 + 排序，返回原数组下标（保证 UI 里点到的还是真实 index）
static func build_order(stacks: Array, category: String, sort_mode: String) -> Array[int]:
	var order: Array[int] = []
	for i in range(stacks.size()):
		var stack = stacks[i]
		if stack == null or not (stack is ItemStack) or stack.item == null:
			continue
		if not matches(stack.item, category):
			continue
		order.append(i)
	var mode := sort_mode
	order.sort_custom(func(a: int, b: int) -> bool:
		return _compare(stacks[a], stacks[b], mode) < 0
	)
	return order


# 只有 ItemData 的列表（比如商人货架）也能用同一套分类 / 排序
static func build_item_order(items: Array, category: String, sort_mode: String) -> Array[int]:
	var order: Array[int] = []
	for i in range(items.size()):
		var item = items[i]
		if item == null or not (item is ItemData) or not matches(item, category):
			continue
		order.append(i)
	var mode := sort_mode
	order.sort_custom(func(a: int, b: int) -> bool:
		return _compare_fields(
			items[a], 1, (items[a] as ItemData).display_name,
			items[b], 1, (items[b] as ItemData).display_name,
			mode
		) < 0
	)
	return order


static func _compare(sa: ItemStack, sb: ItemStack, mode: String) -> int:
	return _compare_fields(
		sa.item, int(sa.count), sa.get_display_name(),
		sb.item, int(sb.count), sb.get_display_name(),
		mode
	)


static func _compare_fields(ia: ItemData, count_a: int, name_a: String, ib: ItemData, count_b: int, name_b: String, mode: String) -> int:
	match mode:
		"value":
			var va := float(ia.base_value) * maxi(count_a, 1)
			var vb := float(ib.base_value) * maxi(count_b, 1)
			if not is_equal_approx(va, vb):
				return -1 if va > vb else 1
		"weight":
			var wa := float(ia.weight) * maxi(count_a, 1)
			var wb := float(ib.weight) * maxi(count_b, 1)
			if not is_equal_approx(wa, wb):
				return -1 if wa > wb else 1
		"count":
			if count_a != count_b:
				return -1 if count_a > count_b else 1
		"name":
			pass
		_:
			var ra := category_rank(category_of(ia))
			var rb := category_rank(category_of(ib))
			if ra != rb:
				return -1 if ra < rb else 1
	var by_name := name_a.nocasecmp_to(name_b)
	if by_name != 0:
		return by_name
	var id_a := str(ia.id)
	var id_b := str(ib.id)
	if id_a == id_b:
		return 0
	return -1 if id_a < id_b else 1


# 行文本前缀：[武器] / [弹药] …
static func tag(item: ItemData) -> String:
	return "[%s] " % category_name(category_of(item))
