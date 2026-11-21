class_name BaseEquipmentView
extends RefCounted

# 基地装备视图：武器槽刷新、部位卡片、装备层显示。
# 装备/卸下动作仍由 BaseScreen 分发。

const PLAYER_LAYOUT_PATH := "res://data/equipment/player_layout.tres"
const GEAR_PARTS := ["head", "torso", "arms", "legs", "feet", "hands"]
const PART_HIT := {
	"head": "head",
	"torso": "thorax",
	"arms": "left_arm",
	"legs": "left_leg",
	"feet": "left_leg",
	"hands": "left_arm",
}


static func refresh_slots(p) -> void:
	for i in range(p._slots.size()):
		var stack: ItemStack = null
		if i < GameState.profile.equipped_weapons.size():
			stack = GameState.profile.equipped_weapons[i]
		p._slots[i].set_stack(stack)


static func build_gear_slots(p) -> void:
	p._gear_layout = load(PLAYER_LAYOUT_PATH) as EquipmentLayoutData
	if p._gear_layout == null:
		push_warning("Base: 找不到玩家装备栏布局 " + PLAYER_LAYOUT_PATH)
		return

	for child in p._gear_row.get_children():
		p._gear_row.remove_child(child)
		child.queue_free()
	p._gear_parts.clear()

	var scene := load("res://scenes/ui/gear_part.tscn") as PackedScene
	for part_id in GEAR_PARTS:
		var view := scene.instantiate() as GearPartView
		p._gear_row.add_child(view)
		view.setup(part_id)
		view.layer_activated.connect(p._on_gear_layer_activated)
		view.layer_context.connect(p._on_gear_layer_context)
		view.drop_received.connect(p._on_gear_part_dropped)
		p._gear_parts[part_id] = view


static func refresh_gear(p) -> void:
	var equipment: Dictionary = GameState.profile.equipment
	for part_id in p._gear_parts:
		var entries: Array = []
		var total_enc := 0
		for slot_id in equipment:
			var stack = equipment[slot_id] as ItemStack
			if stack == null or stack.item == null:
				continue
			var gear := stack.item as GearData
			if gear == null or not gear.covers_display_part(part_id):
				continue
			entries.append({"slot_id": slot_id, "stack": stack, "layer": gear.layer})
			total_enc += gear.get_encumbrance_for(str(PART_HIT.get(part_id, part_id)))

		# 外层在上：外套/挂载排前面
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["layer"]) != int(b["layer"]):
				return int(a["layer"]) > int(b["layer"])
			return str((a["stack"] as ItemStack).item.display_name) < str((b["stack"] as ItemStack).item.display_name)
		)
		var view: GearPartView = p._gear_parts[part_id]
		view.set_layers(entries, total_enc)


static func on_gear_layer_activated(p, slot_id: String) -> void:
	p._unequip_gear_to_stash(slot_id)


static func on_gear_layer_context(p, slot_id: String) -> void:
	p._on_gear_context(slot_id)


# 把衣服直接拖到某个部位卡片上：按 gear_slot 找到真正要放的槽
static func on_gear_part_dropped(p, part_id: String, data: Dictionary) -> void:
	if p._gear_layout == null:
		return
	var stack = data.get("stack") as ItemStack
	if stack == null or stack.item == null:
		return
	var gear := stack.item as GearData
	if gear == null or not gear.covers_display_part(part_id):
		p._set_status("%s 不覆盖这个部位。" % stack.item.display_name)
		return
	var slot: EquipmentSlotData = p._gear_layout.find_slot(gear.gear_slot)
	if slot == null:
		p._set_status("%s 没有对应的装备槽。" % stack.item.display_name)
		return
	p._on_gear_dropped(slot.id, data)
