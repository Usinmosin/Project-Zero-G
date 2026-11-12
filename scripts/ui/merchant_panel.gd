extends CanvasLayer

# 基地商人面板：NPC 立绘/好感度 + 该 NPC 的商品/收购。
# 所有 NPC 和货架都是 data/npcs/*.tres（NpcData / NpcShopEntryData）。

signal data_changed
signal closed

@onready var _currency_label: Label = %CurrencyLabel
@onready var _npc_buttons: VBoxContainer = %NpcButtons
@onready var _portrait: TextureRect = %Portrait
@onready var _placeholder: Label = %Placeholder
@onready var _npc_name: Label = %NpcName
@onready var _npc_title: Label = %NpcTitle
@onready var _npc_description: Label = %NpcDescription
@onready var _affinity_bar: ProgressBar = %AffinityBar
@onready var _affinity_value: Label = %AffinityValue
@onready var _buy_list: VBoxContainer = %BuyList
@onready var _sell_list: VBoxContainer = %SellList
@onready var _status: Label = %StatusLabel
@onready var _close_button: Button = %CloseButton

var _current: NpcData = null
var _buttons: Dictionary = {}          # npc_id -> Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_close_button.pressed.connect(close)


func open(npc_id: String = "") -> void:
	var npcs: Array[NpcData] = ContentRegistry.all_npcs()
	if npcs.is_empty():
		push_warning("MerchantPanel: 没有 NPC 数据")
		return

	show()
	_build_npc_buttons()
	var target := npc_id
	if target == "" or ContentRegistry.get_npc(target) == null:
		target = npcs[0].id
	select_npc(target)


func close() -> void:
	hide()
	closed.emit()


func _build_npc_buttons() -> void:
	_clear(_npc_buttons)
	_buttons.clear()
	var group := ButtonGroup.new()

	for npc in ContentRegistry.all_npcs():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		button.text = "%s   好感 %d" % [npc.display_name, GameState.get_npc_affinity(npc.id)]
		button.pressed.connect(_on_npc_button.bind(npc.id))
		_npc_buttons.add_child(button)
		_buttons[npc.id] = button


func _on_npc_button(npc_id: String) -> void:
	select_npc(npc_id)


func select_npc(npc_id: String) -> void:
	var npc: NpcData = ContentRegistry.get_npc(npc_id)
	if npc == null:
		return
	_current = npc
	_refresh_all()


func _refresh_all() -> void:
	if _current == null:
		return
	_currency_label.text = "资金 ¥%d" % int(GameState.profile.currency)
	_refresh_npc_info()
	_refresh_buttons()
	_build_buy_rows()
	_build_sell_rows()


func _refresh_npc_info() -> void:
	if _current.portrait != null:
		_portrait.texture = _current.portrait
		_placeholder.hide()
	else:
		_portrait.texture = null
		_placeholder.show()

	_npc_name.text = _current.display_name
	_npc_name.add_theme_color_override("font_color", _current.accent_color)
	_npc_title.text = _current.title
	_npc_description.text = _current.description

	var affinity: int = GameState.get_npc_affinity(_current.id)
	_affinity_bar.max_value = float(_current.max_affinity)
	_affinity_bar.value = float(affinity)
	_affinity_value.text = "%d / %d" % [affinity, _current.max_affinity]


func _refresh_buttons() -> void:
	for npc_id in _buttons:
		var button: Button = _buttons[npc_id]
		var npc: NpcData = ContentRegistry.get_npc(npc_id)
		if npc == null:
			continue
		button.text = "%s   好感 %d" % [npc.display_name, GameState.get_npc_affinity(npc_id)]
		button.set_pressed_no_signal(npc_id == _current.id)


func _build_buy_rows() -> void:
	_clear(_buy_list)
	var profile: Profile = GameState.profile
	for entry in _current.shop_entries:
		if entry == null or entry.item == null:
			continue
		var item := entry.item
		var unlocked: bool = _current.can_buy_entry(entry, profile)
		var amount := _buy_amount(item)
		var price: int = _current.buy_price(item, entry) * amount

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.gui_input.connect(_on_row_gui_input.bind(_preview_stack(item)))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_theme_constant_override("separation", 0)

		var name_label := Label.new()
		name_label.text = item.display_name + (" ×%d" % amount if amount > 1 else "")
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(name_label)

		var sub := Label.new()
		sub.add_theme_font_size_override("font_size", 12)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if unlocked:
			sub.text = "价格 ¥%d" % price
			sub.modulate = Color(1, 1, 1, 0.6)
		else:
			sub.text = "锁定：" + _current.unlock_reason(entry, profile)
			sub.modulate = Color(1.0, 0.55, 0.45, 0.9)
		info.add_child(sub)
		row.add_child(info)

		var buy_button := Button.new()
		buy_button.text = "购买"
		buy_button.custom_minimum_size = Vector2(72, 34)
		buy_button.disabled = not unlocked
		buy_button.pressed.connect(_on_buy_pressed.bind(entry))
		row.add_child(buy_button)

		_buy_list.add_child(row)

	if _current.shop_entries.is_empty():
		_buy_list.add_child(_make_hint("这个商人暂时没有商品"))


func _build_sell_rows() -> void:
	_clear(_sell_list)
	var profile: Profile = GameState.profile
	var stash: Array = profile.stash
	var shown := 0

	for i in range(stash.size()):
		var stack: ItemStack = stash[i]
		if stack == null or stack.item == null:
			continue
		if not _current.accepts_sell(stack.item):
			continue

		shown += 1
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.gui_input.connect(_on_row_gui_input.bind(stack))
		var name_label := Label.new()
		name_label.text = "%s ×%d" % [stack.item.display_name, stack.count]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(name_label)

		var price := Label.new()
		price.text = "¥%d/件" % _current.sell_price(stack.item)
		price.custom_minimum_size = Vector2(70, 0)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(price)

		var btn_one := Button.new()
		btn_one.text = "卖 1"
		btn_one.custom_minimum_size = Vector2(58, 28)
		btn_one.pressed.connect(_on_sell_pressed.bind(i, false))
		row.add_child(btn_one)

		var btn_all := Button.new()
		btn_all.text = "全卖"
		btn_all.custom_minimum_size = Vector2(58, 28)
		btn_all.pressed.connect(_on_sell_pressed.bind(i, true))
		row.add_child(btn_all)

		_sell_list.add_child(row)

	if shown == 0:
		_sell_list.add_child(_make_hint("这个商人不收购你仓库里的东西"))


func _on_buy_pressed(entry: NpcShopEntryData) -> void:
	var profile: Profile = GameState.profile
	if not _current.can_buy_entry(entry, profile):
		_set_status("未解锁：" + _current.unlock_reason(entry, profile))
		return

	var item := entry.item
	var amount := _buy_amount(item)
	var cost: int = _current.buy_price(item, entry) * amount
	if int(profile.currency) < cost:
		_set_status("资金不足：需要 ¥%d，当前 ¥%d" % [cost, int(profile.currency)])
		return

	profile.currency = int(profile.currency) - cost
	_add_to_stash(item, amount)
	GameState.add_npc_affinity(_current.id, _current.affinity_per_trade)
	_refresh_all()
	data_changed.emit()
	_set_status("从%s买入 %s ×%d，花费 ¥%d" % [_current.display_name, item.display_name, amount, cost])


func _on_sell_pressed(index: int, sell_all: bool) -> void:
	var profile: Profile = GameState.profile
	var stash: Array = profile.stash
	if index < 0 or index >= stash.size():
		return
	var stack: ItemStack = stash[index]
	if stack == null or stack.item == null:
		return
	if not _current.accepts_sell(stack.item):
		return

	var amount := stack.count if sell_all else 1
	amount = mini(amount, stack.count)
	var income: int = _current.sell_price(stack.item) * amount
	profile.currency = int(profile.currency) + income
	stack.count -= amount
	if stack.count <= 0:
		stash.remove_at(index)

	GameState.add_npc_affinity(_current.id, _current.affinity_per_trade)
	_refresh_all()
	data_changed.emit()
	_set_status("卖出 %s ×%d，获得 ¥%d" % [stack.item.display_name, amount, income])


func _on_row_gui_input(event: InputEvent, stack: ItemStack) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			ItemUI.show_info(stack)
			get_viewport().set_input_as_handled()


func _preview_stack(item: ItemData) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = item
	stack.count = 1
	if item is WeaponData:
		var weapon := item as WeaponData
		stack.weapon_state = WeaponState.new()
		stack.weapon_state.magazine_ammo = weapon.max_ammo
		stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(weapon.caliber)
		stack.weapon_state.current_durability = weapon.max_durability
	return stack


func _add_to_stash(item: ItemData, amount: int) -> void:
	var stash: Array = GameState.profile.stash
	var remaining := amount

	if item.max_stack > 1:
		for existing in stash:
			if existing == null or existing.item == null:
				continue
			if existing.item.id != item.id:
				continue
			var available: int = int(item.max_stack) - int(existing.count)
			if available <= 0:
				continue
			var moved: int = mini(available, remaining)
			existing.count += moved
			remaining -= moved
			if remaining <= 0:
				return

	while remaining > 0:
		var new_stack := ItemStack.new()
		new_stack.item = item
		new_stack.count = mini(item.max_stack, remaining)
		if item is WeaponData:
			var weapon := item as WeaponData
			new_stack.count = 1
			new_stack.weapon_state = WeaponState.new()
			new_stack.weapon_state.magazine_ammo = weapon.max_ammo
			new_stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(weapon.caliber)
			new_stack.weapon_state.current_durability = weapon.max_durability
		stash.append(new_stack)
		remaining -= new_stack.count


func _buy_amount(item: ItemData) -> int:
	if item is AmmoData:
		return mini(30, maxi(item.max_stack, 1))
	return 1


func _make_hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = Color(1, 1, 1, 0.5)
	return label


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _set_status(text: String) -> void:
	_status.text = text
