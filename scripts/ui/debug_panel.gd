extends CanvasLayer

var _god_toggle: CheckBox = null
var _fly_toggle: CheckBox = null
var _speed_toggle: CheckBox = null


func _ready() -> void:
	# 默认隐藏
	add_to_group("debug_panel")
	hide()
	
	# 绑定按钮
	$PanelContainer/VBoxContainer/Btn_9mm.pressed.connect(func(): _give_item("ammo_9x19", 60))
	$PanelContainer/VBoxContainer/Btn_762.pressed.connect(func(): _give_item("ammo_762x39", 60))
	$PanelContainer/VBoxContainer/Btn_Medkit.pressed.connect(func(): _give_item("medkit", 2))
	$PanelContainer/VBoxContainer/Btn_Pistol.pressed.connect(func(): _give_item("pistol_m9", 1))
	$PanelContainer/VBoxContainer/Btn_Rifle.pressed.connect(func(): _give_item("rifle_ak", 1))
	$PanelContainer/VBoxContainer/Btn_Close.pressed.connect(close)

	var melee_button := Button.new()
	melee_button.text = "给近战测试武器"
	melee_button.pressed.connect(func(): _give_item("melee_test_blade", 1))
	$PanelContainer/VBoxContainer.add_child(melee_button)
	$PanelContainer/VBoxContainer.move_child(melee_button, $PanelContainer/VBoxContainer/Btn_Close.get_index())

	var refresh_button := Button.new()
	refresh_button.text = "刷新敌人（F1 测试）"
	refresh_button.pressed.connect(_refresh_enemies)
	$PanelContainer/VBoxContainer.add_child(refresh_button)
	$PanelContainer/VBoxContainer.move_child(refresh_button, $PanelContainer/VBoxContainer/Btn_Close.get_index())

	_build_test_toggles()


# 地图测试开关：上帝模式 / 飞行 / 加速，全部可随时开关
func _build_test_toggles() -> void:
	var box: VBoxContainer = $PanelContainer/VBoxContainer
	var close_index: int = $PanelContainer/VBoxContainer/Btn_Close.get_index()

	var group := VBoxContainer.new()
	group.name = "TestToggles"
	group.add_theme_constant_override("separation", 2)
	box.add_child(group)
	box.move_child(group, close_index)

	var header := Label.new()
	header.text = "—— 测试开关 ——"
	header.add_theme_font_size_override("font_size", 12)
	header.modulate = Color(1, 1, 1, 0.6)
	group.add_child(header)

	_god_toggle = _make_toggle("上帝模式（无敌，敌人无视你）")
	_god_toggle.toggled.connect(_on_god_toggled)
	group.add_child(_god_toggle)

	_fly_toggle = _make_toggle("飞行（无重力 / 穿墙）")
	_fly_toggle.toggled.connect(_on_fly_toggled)
	group.add_child(_fly_toggle)

	_speed_toggle = _make_toggle("加速移动")
	_speed_toggle.toggled.connect(_on_speed_toggled)
	group.add_child(_speed_toggle)

	var hint := Label.new()
	hint.text = "飞行：空格上升，C / 蹲键下降。开关立即生效。"
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.5)
	group.add_child(hint)


func _make_toggle(text: String) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.text = text
	toggle.add_theme_font_size_override("font_size", 13)
	return toggle


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _on_god_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_god_mode"):
		player.set_god_mode(pressed)


func _on_fly_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_flying"):
		player.set_flying(pressed)


func _on_speed_toggled(pressed: bool) -> void:
	var player := _player()
	if player != null and player.has_method("set_debug_speed"):
		player.set_debug_speed(pressed)


func _refresh_enemies() -> void:
	var session = get_tree().get_first_node_in_group("raid_session")
	if session != null and session.has_method("refresh_enemies"):
		session.refresh_enemies()


func open() -> void:
	_sync_toggles()
	show()
	UiState.push(self)


# 打开面板时同步玩家的实际状态（例如玩家用其他方式改过）
func _sync_toggles() -> void:
	var player := _player()
	if player == null:
		return
	if _god_toggle != null:
		_god_toggle.set_pressed_no_signal(player.is_god_mode() if player.has_method("is_god_mode") else false)
	if _fly_toggle != null:
		_fly_toggle.set_pressed_no_signal(player.is_flying() if player.has_method("is_flying") else false)
	if _speed_toggle != null:
		_speed_toggle.set_pressed_no_signal(player.is_debug_speed() if player.has_method("is_debug_speed") else false)


func close() -> void:
	hide()
	UiState.remove(self)

# 使用 ContentRegistry 查物品并塞进背包
func _give_item(item_id: String, count: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		print("没找到玩家或背包")
		return
		
	# 从全局物品数据库里找这个物品
	var item_data: ItemData = ContentRegistry.get_item(item_id)
	if item_data == null:
		print("找不到物品ID: ", item_id)
		return
		
	# 如果是武器，给它生成一个满弹匣状态
	var w_state: WeaponState = null
	if item_data is WeaponData:
		w_state = WeaponState.new()
		w_state.magazine_ammo = (item_data as WeaponData).max_ammo
		
	# 加入背包
		# 加入背包（显式声明为 int，解决类型推断报错）
	var result: int = player.inventory.add(item_data, count, w_state)
	
	if result == 0:
		print("获得物品: ", item_data.display_name, " x", count)
	else:
		print("背包满了，无法获得: ", item_data.display_name)
