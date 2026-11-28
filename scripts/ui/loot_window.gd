extends CanvasLayer

@onready var title_label: Label = %TitleLabel
@onready var corpse_list: VBoxContainer = %CorpseList
@onready var player_list: VBoxContainer = %PlayerList
@onready var equipped_label: Label = %EquippedLabel
@onready var equipped_list: VBoxContainer = %EquippedList
@onready var close_button: Button = %CloseButton

var current_corpse: Node = null
var player_inventory: Inventory = null
var _opened := false

func _ready() -> void:
	add_to_group("loot_window")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not close_button.pressed.is_connected(close_loot):
		close_button.pressed.connect(close_loot)

func open_loot(corpse: Node) -> void:
	if corpse == null: return
	current_corpse = corpse
	player_inventory = _find_player_inventory()
	_opened = true
	visible = true
	UiState.push(self)
	_refresh()

func close_loot() -> void:
	_opened = false
	visible = false
	current_corpse = null
	ItemUI.close_all()
	UiState.remove(self)


# UiState 用统一的 close() 关闭最上层
func close() -> void:
	close_loot()

func _unhandled_input(event: InputEvent) -> void:
	if not _opened: return
	if event.is_action_pressed("interact"):
		close_loot()
		get_viewport().set_input_as_handled()

func _find_player_inventory() -> Inventory:
	var player = get_tree().get_first_node_in_group("player")
	if player == null: return null
	return player.get_node_or_null("Inventory") as Inventory

func _refresh() -> void:
	for child in corpse_list.get_children():
		child.queue_free()
	for child in player_list.get_children():
		child.queue_free()
	for child in equipped_list.get_children():
		child.queue_free()

	if current_corpse == null:
		return

	if current_corpse.has_method("get_display_name"):
		title_label.text = "搜刮 · " + current_corpse.get_display_name()

	# 尸体装备栏（武器 / 护甲 / 头盔 / 弹挂）
	var equipped: Array = []
	if current_corpse.has_method("get_equipment_loot"):
		equipped = current_corpse.get_equipment_loot()
	equipped_label.visible = not equipped.is_empty()
	equipped_list.visible = not equipped.is_empty()
	for entry in equipped:
		_add_equipment_button(entry)

	# 容器本体（玩家丢在地上的裤子等）
	if current_corpse.has_method("take_container"):
		var take_all_btn := Button.new()
		take_all_btn.text = "拿走整个容器（含内容）"
		take_all_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		take_all_btn.pressed.connect(_on_take_container)
		corpse_list.add_child(take_all_btn)

	# 尸体携带的物品
	var corpse_items = current_corpse.get_loot_items()
	for i in range(corpse_items.size()):
		_add_item_button(corpse_list, corpse_items[i], true, i)

	# 玩家背包
	if player_inventory != null:
		var inv_items = player_inventory.items
		for i in range(inv_items.size()):
			_add_item_button(player_list, inv_items[i], false, i)


func _add_equipment_button(entry: Dictionary) -> void:
	var stack: ItemStack = entry.get("stack")
	if stack == null or stack.item == null:
		return
	var btn := Button.new()
	btn.text = "[%s]  %s" % [entry.get("slot_name", "装备"), stack.get_display_name()]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.pressed.connect(_on_equipment_pressed.bind(str(entry.get("slot_id", ""))))
	btn.gui_input.connect(_on_item_button_gui_input.bind(stack))
	equipped_list.add_child(btn)


func _on_equipment_pressed(slot_id: String) -> void:
	if current_corpse == null or player_inventory == null or slot_id == "":
		return

	# 先检查容量，避免拿下来又塞不回去
	var equipped: Array = current_corpse.get_equipment_loot() if current_corpse.has_method("get_equipment_loot") else []
	var target: ItemStack = null
	for entry in equipped:
		if str(entry.get("slot_id", "")) == slot_id:
			target = entry.get("stack")
			break
	if target == null:
		return
	if not player_inventory.can_add(target.item, target.count):
		return

	var stack: ItemStack = current_corpse.take_equipment_item(slot_id)
	if stack == null:
		return
	if player_inventory.add(stack.item, stack.count, stack.weapon_state) != 0:
		# 理论上不会发生（上面已检查），保险起见放回装备栏
		if current_corpse.has_method("equip_item_back"):
			current_corpse.equip_item_back(slot_id, stack)
		return

	EventBus.skill_exp_gained.emit("looting", 10.0)
	_refresh()

func _add_item_button(parent: VBoxContainer, stack: ItemStack, from_corpse: bool, index: int) -> void:
	if stack == null or stack.item == null: return
	var btn := Button.new()
	btn.text = "%s  x%d" % [stack.get_display_name(), stack.count]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.pressed.connect(_on_item_pressed.bind(from_corpse, index))
	btn.gui_input.connect(_on_item_button_gui_input.bind(stack))
	parent.add_child(btn)

func _on_item_button_gui_input(event: InputEvent, stack: ItemStack) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			ItemUI.show_info(stack)
			get_viewport().set_input_as_handled()


func _on_item_pressed(from_corpse: bool, index: int) -> void:
	var take_all := Input.is_key_pressed(KEY_SHIFT)
	if from_corpse:
		_take_from_corpse(index, take_all)
	else:
		_put_back_to_corpse(index, take_all)
	_refresh()

func _take_from_corpse(index: int, take_all: bool) -> void:
	if current_corpse == null or player_inventory == null: return
	var corpse_items = current_corpse.get_loot_items()
	if index >= corpse_items.size(): return
	if corpse_items[index] == null or corpse_items[index].item == null or corpse_items[index].count <= 0:
		return

	var stack = corpse_items[index]
	var want = stack.count if take_all else 1

	# 整堆转移时保留容器内容 / 耐久 / 武器状态
	var err := 1
	if want >= stack.count:
		err = player_inventory.add_stack(stack)
	else:
		err = player_inventory.add(stack.item, want, stack.weapon_state)
	if err == 0: # 返回 0 代表添加成功
		
		current_corpse.take_item(index, want)
		# 【新增】搜刮成功，发经验！
		EventBus.skill_exp_gained.emit("looting", 10.0) 
		# 这里给 10 点经验，方便你测试，按上述公式，点 10 次就能升到 2 级
		
		
func _put_back_to_corpse(index: int, put_all: bool) -> void:
	if current_corpse == null or player_inventory == null: return
	var inv_items = player_inventory.items
	if index >= inv_items.size(): return

	var stack = inv_items[index]
	var want = stack.count if put_all else 1

	# 使用你的 Inventory 接口：remove_item(item_id, count)
	# 注意：你这边的 remove_item 是基于 item_id 扣除的
	var success = player_inventory.remove_item(stack.item.id, want)
	if success:
		current_corpse.add_loot_item(stack.item, want)

# 把整个容器（连同里面的东西）拿走
func _on_take_container() -> void:
	if current_corpse == null or player_inventory == null:
		return
	if not current_corpse.has_method("take_container"):
		return
	# 先看背包能不能放下（容器体积 + 内容体积）
	var probe = current_corpse
	var stack: ItemStack = probe.item_stack if "item_stack" in probe else null
	if stack != null and not player_inventory.can_add_stack(stack):
		return
	var taken: ItemStack = current_corpse.take_container()
	current_corpse = null
	if taken != null:
		player_inventory.add_stack(taken)
		EventBus.skill_exp_gained.emit("looting", 10.0)
	close_loot()