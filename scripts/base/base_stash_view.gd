class_name BaseStashView
extends RefCounted

# 基地仓库 / 背包列表：分类条、行构建、容量/负重文本。
# 列表数据仍来自 Profile 与 Inventory，这里只负责视图。

const SOURCE_STASH := "stash"
const SOURCE_BACKPACK := "backpack"


static func build_filters(p) -> void:
	var stash_scroll: Node = p._stash_list.get_parent()
	var stash_box: Node = stash_scroll.get_parent()
	p._stash_filter = ItemFilterBar.new()
	stash_box.add_child(p._stash_filter)
	stash_box.move_child(p._stash_filter, stash_scroll.get_index())

	var backpack_scroll: Node = p._backpack_list.get_parent()
	var backpack_box: Node = backpack_scroll.get_parent()
	p._backpack_filter = ItemFilterBar.new()
	backpack_box.add_child(p._backpack_filter)
	backpack_box.move_child(p._backpack_filter, backpack_scroll.get_index())

	if not Settings.inventory_view_changed.is_connected(p._on_inventory_view_changed):
		Settings.inventory_view_changed.connect(p._on_inventory_view_changed)


static func on_inventory_view_changed(p, _category: String, _sort_mode: String) -> void:
	refresh_stash(p)
	refresh_backpack(p)


static func refresh_stash(p) -> void:
	clear_rows(p._stash_list)
	var stash: Array = GameState.profile.stash
	var order: Array = ItemCatalog.build_order(stash, Settings.inventory_category, Settings.inventory_sort)
	for i in order:
		var stack: ItemStack = stash[i]
		if stack == null or stack.item == null:
			continue
		add_row(p, p._stash_list, SOURCE_STASH, i, stack, p._stash_zone)
	p._stash_empty.text = "仓库是空的。" if stash.is_empty() else "仓库里没有该分类的物品。"
	p._stash_empty.visible = p._stash_list.get_child_count() == 0
	if p._stash_filter != null:
		p._stash_filter.set_counts(p._stash_list.get_child_count(), stash.size())


static func refresh_backpack(p) -> void:
	clear_rows(p._backpack_list)
	var items: Array = p._backpack_model.items
	var order: Array = ItemCatalog.build_order(items, Settings.inventory_category, Settings.inventory_sort)
	for i in order:
		var stack: ItemStack = items[i]
		if stack == null or stack.item == null:
			continue
		add_row(p, p._backpack_list, SOURCE_BACKPACK, i, stack, p._backpack_zone)
	p._backpack_empty.text = "背包是空的，可以从仓库拖入弹药和医疗包。" if items.is_empty() else "背包里没有该分类的物品。"
	p._backpack_empty.visible = p._backpack_list.get_child_count() == 0
	if p._backpack_filter != null:
		p._backpack_filter.set_counts(p._backpack_list.get_child_count(), items.size())

	var overweight: bool = p._backpack_model.is_overweight()
	p._backpack_info.text = "容积 %.1f / %.1f    负重 %.1f / %.1f%s" % [
		p._backpack_model.get_total_volume(),
		p._backpack_model.max_volume,
		p._backpack_model.get_total_weight(),
		p._backpack_model.max_weight,
		"  （超重）" if overweight else "",
	]
	p._backpack_info.add_theme_color_override(
		"font_color",
		Color(1.0, 0.45, 0.4) if overweight else Color(0.78, 0.82, 0.88)
	)


static func add_row(p, parent: VBoxContainer, source: String, index: int, stack: ItemStack, zone: ItemDropZone) -> void:
	var row := BaseItemRow.new()
	row.drop_zone = zone
	row.setup(source, index, stack)
	row.row_pressed.connect(p._on_row_pressed)
	row.context_requested.connect(p._on_row_context)
	row.reload_requested.connect(p._on_row_reload_requested)
	parent.add_child(row)


static func clear_rows(parent: VBoxContainer) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
