class_name InventoryContainerTab
extends RefCounted

# 背包列表 / 容器 Tab 的构建逻辑。
# 状态仍由 InventoryPanel 持有（_active_container），这里只负责刷新与取出。


static func active_items(p) -> Array[ItemStack]:
	if p._active_container != null:
		return p._active_container.contents
	if p._player == null or p._player.inventory == null:
		return []
	return p._player.inventory.items


static func refresh_list(p) -> void:
	if p._player == null or p._player.inventory == null:
		return
	refresh_tabs(p)
	var inv: Inventory = p._player.inventory
	var list: ItemList = p._list
	list.clear()
	var items: Array[ItemStack] = active_items(p)
	var order: Array = ItemCatalog.build_order(items, Settings.inventory_category, Settings.inventory_sort)
	for idx in order:
		var stack: ItemStack = items[idx]
		if stack == null or stack.item == null:
			continue
		var line: String = ItemCatalog.tag(stack.item) + stack.get_display_name()
		if stack.count > 1:
			line += "  ×%d" % stack.count
		if p._active_container == null and stack.item is WeaponData:
			line += "  [双击装备]"
		elif p._active_container != null:
			line += "  [右键取出]"
		var row: int = list.add_item(line)
		# 行号 ≠ 数组下标：分类/排序后要把真实 index 存进 metadata
		list.set_item_metadata(row, idx)
		if stack.item.icon != null:
			list.set_item_icon(row, stack.item.icon)
		list.add_theme_constant_override("icon_max_width", 18)
		list.set_item_custom_fg_color(row, ItemCatalog.category_color(ItemCatalog.category_of(stack.item)))
	if p._filter_bar != null:
		p._filter_bar.set_counts(order.size(), items.size())

	if p._active_container != null:
		p._capacity_label.text = "容器 %.1f / %.1f    内容重量 %.2f kg" % [
			p._active_container.get_contents_volume(),
			ItemContainerService.get_capacity(p._active_container),
			p._active_container.get_contents_weight(),
		]
	else:
		var weight_text: String = "负重 %.1f / %.1f" % [inv.get_total_weight(), inv.max_weight]
		if p._player.has_method("get_carried_weight"):
			weight_text = "负重 %.1f / %.1f" % [p._player.get_carried_weight(), p._player.get_weight_capacity()]
			if p._player.is_overweight():
				weight_text += "（超重）"
		p._capacity_label.text = "容积 %.1f / %.1f    %s" % [
			inv.get_total_volume(),
			inv.max_volume,
			weight_text,
		]


static func refresh_tabs(p) -> void:
	if p._container_tabs == null:
		return
	var worn: Array = p._worn_container_stacks()
	if p._active_container != null and not worn.has(p._active_container):
		p._active_container = null
	for child in p._container_tabs.get_children():
		child.queue_free()

	var bag_btn := Button.new()
	bag_btn.text = "背包"
	bag_btn.toggle_mode = true
	bag_btn.button_pressed = p._active_container == null
	bag_btn.pressed.connect(p._select_container.bind(null))
	p._container_tabs.add_child(bag_btn)

	for stack in worn:
		var btn := Button.new()
		btn.text = "%s %.1f/%.1f" % [
			stack.get_display_name(),
			stack.get_contents_volume(),
			ItemContainerService.get_capacity(stack),
		]
		btn.toggle_mode = true
		btn.button_pressed = stack == p._active_container
		btn.pressed.connect(p._select_container.bind(stack))
		p._container_tabs.add_child(btn)


static func select_container(p, stack: ItemStack) -> void:
	# 容器被脱下/丢弃后自动回到背包视图
	if stack != null and not p._worn_container_stacks().has(stack):
		stack = null
	p._active_container = stack
	p._refresh_list()


static func take_out(p, index: int) -> void:
	if p._active_container == null or p._player == null or p._player.inventory == null:
		return
	var taken := ItemContainerService.take_at(p._active_container, index)
	if taken == null:
		return
	if p._player.inventory.add_stack(taken) != 0:
		# 背包放不下就放回去
		ItemContainerService.store(p._active_container, taken.item, taken.count, taken.weapon_state)
		p._status("背包放不下。")
		return
	p._refresh_all()
	p._status("已取出 %s。" % taken.item.display_name)
