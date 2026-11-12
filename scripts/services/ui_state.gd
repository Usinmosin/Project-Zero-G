extends Node

# 统一管理 Raid 内的模态界面（背包 / 调试 / 搜刮 / 改装 / 物品详情 / 暂停）。
# - 有任意模态界面打开时暂停游戏、显示鼠标
# - Esc 关闭最上层；没有界面时切换暂停菜单
# - Tab 切换背包；F1 切换调试面板
# 这样就不会出现“菜单还开着但角色能走”或多个脚本抢 Esc 的情况。

var _stack: Array[Node] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_raid() -> bool:
	return get_tree().get_first_node_in_group("raid_session") != null


func is_open() -> bool:
	return not _stack.is_empty()


func push(panel: Node) -> void:
	if panel == null or not is_raid() or _stack.has(panel):
		return
	_stack.append(panel)
	_apply()


func remove(panel: Node) -> void:
	if panel == null:
		return
	_stack.erase(panel)
	_apply()


# 场景切换/结算时清空，不在这里强行改 paused
func clear() -> void:
	_stack.clear()


# 结算时强制关掉所有叠着的界面
func force_close_all() -> void:
	var list := _stack.duplicate()
	_stack.clear()
	for panel in list:
		if not is_instance_valid(panel):
			continue
		if panel.has_method("close"):
			panel.close()
		elif panel is CanvasLayer:
			panel.hide()
		elif panel is Control:
			panel.hide()


func _apply() -> void:
	if not is_raid():
		return
	if _stack.is_empty():
		if _raid_over():
			return
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not is_raid():
		return
	# 结算界面显示后，不再响应 Esc/Tab/F1
	if _raid_over():
		return

	if event.is_action_pressed("ui_cancel"):
		if _stack.is_empty():
			_toggle_pause()
		else:
			_close_top()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("inventory"):
		_toggle_modal("inventory_panel")
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("debug_menu"):
		_toggle_modal("debug_panel")
		get_viewport().set_input_as_handled()


func _toggle_modal(group: String) -> void:
	var panel = get_tree().get_first_node_in_group(group)
	if panel == null:
		return
	# 暂停菜单打开时，不允许再叠背包/调试
	if _pause_visible():
		return
	if panel.visible:
		if panel.has_method("close"):
			panel.close()
		else:
			panel.hide()
			remove(panel)
		return
	# 只允许一个顶层界面
	if not _stack.is_empty():
		return
	if panel.has_method("open"):
		panel.open()
	else:
		panel.show()
		push(panel)


func _toggle_pause() -> void:
	var pause_menu = get_tree().get_first_node_in_group("pause_menu")
	if pause_menu == null:
		return
	if pause_menu.visible:
		pause_menu.close()
	else:
		pause_menu.open()


func _close_top() -> void:
	if _stack.is_empty():
		return
	var panel = _stack.back()
	if is_instance_valid(panel) and panel.has_method("close"):
		panel.close()
	else:
		if is_instance_valid(panel):
			panel.hide()
		remove(panel)


func _pause_visible() -> bool:
	var pause_menu = get_tree().get_first_node_in_group("pause_menu")
	return pause_menu != null and pause_menu.visible


func _raid_over() -> bool:
	var session = get_tree().get_first_node_in_group("raid_session")
	return session != null and session.has_method("is_ended") and session.is_ended()
