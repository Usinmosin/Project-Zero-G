class_name InventoryEquipmentTab
extends RefCounted

# 装备页：武器槽 / 服装护甲槽的构建与刷新。
# 拖拽/双击动作仍由 InventoryPanel 分发，这里只负责槽位本身。

const WEAPON_SLOT_SCENE := preload("res://scenes/ui/weapon_slot.tscn")
const GEAR_SLOT_SCENE := preload("res://scenes/ui/gear_slot.tscn")


static func build_slots(p) -> void:
	# 武器槽（4 个）：0/1 长枪，2 手枪，3 近战
	for child in p._weapon_slots_row.get_children():
		p._weapon_slots_row.remove_child(child)
		child.queue_free()
	p._weapon_slots.clear()
	for i in range(4):
		var slot = WEAPON_SLOT_SCENE.instantiate()
		slot.slot_index = i
		slot.accepts_long = i in [0, 1]
		slot.accepts_pistol = i == 2
		slot.accepts_melee = i == 3
		slot.hotkey_editable = true
		p._weapon_slots_row.add_child(slot)
		slot.context_requested.connect(p._on_weapon_slot_context)
		slot.drop_received.connect(p._on_weapon_slot_dropped)
		slot.hotkey_requested.connect(p._on_hotkey_requested)
		p._weapon_slots.append(slot)

	# 服装/护甲槽（按玩家装备栏布局生成）
	for child in p._gear_slots_row.get_children():
		p._gear_slots_row.remove_child(child)
		child.queue_free()
	p._gear_views.clear()
	if p._equipment == null or p._equipment.layout == null:
		return
	for slot_data in p._equipment.get_slots():
		var view = GEAR_SLOT_SCENE.instantiate()
		p._gear_slots_row.add_child(view)
		view.setup(slot_data)
		view.context_requested.connect(p._on_gear_slot_context)
		view.drop_received.connect(p._on_gear_slot_dropped)
		p._gear_views[slot_data.id] = view


static func refresh(p) -> void:
	if p._wc != null:
		for i in range(p._weapon_slots.size()):
			var stack: ItemStack = null
			if i < p._wc._slots.size():
				stack = p._wc._slots[i]
			p._weapon_slots[i].set_stack(stack)
			p._weapon_slots[i].set_hotkey(p._wc.get_slot_hotkey(i))

	if p._equipment != null:
		for slot_id in p._gear_views:
			var view: GearSlotView = p._gear_views[slot_id]
			view.set_stack(p._equipment.get_slot_stack(slot_id))
			view.set_blocked(p._equipment.is_slot_blocked(slot_id))
