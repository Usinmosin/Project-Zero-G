class_name BaseContainerActions
extends RefCounted

# 基地穿着容器动作：取出容器内物品、把仓库/背包物品放进穿着容器。
# “取出”和“放入”各自一个 PopupMenu，避免共用 id_pressed 时接错处理函数。

const SOURCE_STASH := "stash"
const SOURCE_BACKPACK := "backpack"


static func worn_container_stacks(p) -> Array:
	var out: Array = []
	var gear_slots: Dictionary = GameState.profile.equipment
	for slot_id in gear_slots:
		var stack := gear_slots[slot_id] as ItemStack
		if stack != null and stack.is_container():
			out.append(stack)
	return out


static func context_open_container(p, source: String, index: int) -> void:
	var stack: ItemStack = p._stack_for_context(source, index)
	if stack == null or not stack.is_container():
		return
	if p._container_menu == null:
		p._container_menu = PopupMenu.new()
		p._container_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		p.add_child(p._container_menu)
		p._container_menu.id_pressed.connect(p._on_container_item_selected)
	p._container_menu.clear()
	p._container_menu_stack = stack
	for i in range(stack.contents.size()):
		var child: ItemStack = stack.contents[i]
		if child == null or child.item == null:
			continue
		p._container_menu.add_item("%s ×%d" % [child.get_display_name(), child.count], i)
	if p._container_menu.item_count == 0:
		p._container_menu.add_item("（空）", -1)
		p._container_menu.set_item_disabled(0, true)
	p._container_menu.popup(Rect2i(Vector2i(p.get_viewport().get_mouse_position()), Vector2i(220, 12 * 28)))


static func on_container_item_selected(p, id: int) -> void:
	if p._container_menu_stack == null or id < 0:
		return
	var taken := ItemContainerService.take_at(p._container_menu_stack, id)
	if taken == null:
		return
	GameState.profile.stash.append(taken)
	p._set_status("从 %s 取出 %s。" % [p._container_menu_stack.get_display_name(), taken.item.display_name])
	p._persist()
	p._refresh_all()


static func context_store_in_container(p, source: String, index: int) -> void:
	var stack: ItemStack = p._stack_for_context(source, index)
	if stack == null or stack.item == null:
		return
	var containers := worn_container_stacks(p)
	var usable: Array = []
	for c in containers:
		if ItemContainerService.can_store(c, stack.item, stack.count):
			usable.append(c)
	if usable.is_empty():
		p._set_status("没有能放下它的容器。")
		return
	if p._store_menu == null:
		p._store_menu = PopupMenu.new()
		p._store_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		p.add_child(p._store_menu)
		p._store_menu.id_pressed.connect(p._on_store_container_selected)
	p._store_menu.clear()
	p._store_sources = usable
	for i in range(usable.size()):
		var c: ItemStack = usable[i]
		p._store_menu.add_item("%s  %s" % [c.get_display_name(), ItemContainerService.describe(c)], i)
	p._store_source = source
	p._store_index = index
	p._store_menu.popup(Rect2i(Vector2i(p.get_viewport().get_mouse_position()), Vector2i(240, 12 * 28)))


static func on_store_container_selected(p, id: int) -> void:
	if id < 0 or id >= p._store_sources.size():
		return
	var target: ItemStack = p._store_sources[id]
	var stack: ItemStack = p._stack_for_context(p._store_source, p._store_index)
	if stack == null or stack.item == null:
		return
	if ItemContainerService.store(target, stack.item, stack.count, stack.weapon_state) != 0:
		p._set_status("放不进去。")
		return
	remove_source_stack(p, p._store_source, p._store_index)
	p._set_status("已放进 %s。" % target.get_display_name())
	p._persist()
	p._refresh_all()


static func remove_source_stack(p, source: String, index: int) -> void:
	if index < 0:
		return
	if source == SOURCE_STASH:
		if index < GameState.profile.stash.size():
			GameState.profile.stash.remove_at(index)
	elif source == SOURCE_BACKPACK:
		if index < p._backpack_model.items.size():
			p._backpack_model.items.remove_at(index)
