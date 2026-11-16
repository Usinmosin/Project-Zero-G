extends Node

# 全局物品 UI：右键菜单 + 物品详情二级界面。
# 任何界面都可以调用：
#   ItemUI.open_context(stack, ["equip","view","drop"], callback)
#   ItemUI.show_info(stack)
# "view" 由本管理器直接处理，不会回调。

const INFO_SCENE := preload("res://scenes/ui/item_info_panel.tscn")

const LABELS := {
	"equip": "立即装备",
	"unequip": "卸下装备",
	"view": "查看",
	"use": "使用",
	"drop": "丢弃",
	"mod": "改装",
	"unload": "退出弹匣",
	"reload": "装填",
	"rename": "武器改名",
	"repair": "修理",
	"change_ammo": "更改弹种",
	"bind_quick": "绑定快捷栏",
	"store_container": "放进容器",
	"open_container": "查看容器",
	"take_out": "取出到背包",
}

var _menu: PopupMenu
var _info = null
var _weapon_info: WeaponInfoPanel = null
var _stack: ItemStack = null
var _callback: Callable
var _rename_dialog: ConfirmationDialog = null
var _rename_edit: LineEdit = null
var _rename_stack: ItemStack = null
var _ammo_menu: PopupMenu = null
var _ammo_ids: Array[String] = []
var _ammo_callback: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_menu = PopupMenu.new()
	_menu.name = "ItemContextMenu"
	_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_menu.id_pressed.connect(_on_menu_id_pressed)
	add_child(_menu)

	_info = INFO_SCENE.instantiate()
	add_child(_info)
	_info.hide()
	_weapon_info = WeaponInfoPanel.new()
	add_child(_weapon_info)

	_rename_dialog = ConfirmationDialog.new()
	_rename_dialog.title = "武器改名"
	_rename_dialog.ok_button_text = "保存"
	_rename_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(300, 0)
	_rename_dialog.add_child(box)
	_rename_edit = LineEdit.new()
	_rename_edit.max_length = 24
	_rename_edit.placeholder_text = "留空则恢复原武器名"
	box.add_child(_rename_edit)
	_rename_dialog.confirmed.connect(_on_rename_confirmed)
	_rename_dialog.canceled.connect(_rename_dialog.hide)
	add_child(_rename_dialog)

	_ammo_menu = PopupMenu.new()
	_ammo_menu.id_pressed.connect(_on_ammo_selected)
	add_child(_ammo_menu)


func open_context(stack: ItemStack, actions: Array, callback: Callable = Callable()) -> void:
	if stack == null or stack.item == null:
		return
	_stack = stack
	_callback = callback

	_menu.clear()
	var id := 0
	for action in actions:
		var key := str(action)
		var label := str(LABELS.get(key, ""))
		if label == "":
			continue
		_menu.add_item(label, id)
		_menu.set_item_metadata(id, key)
		id += 1

	if _menu.item_count == 0:
		return

	_menu.reset_size()
	var mouse := get_viewport().get_mouse_position()
	var menu_size := Vector2i(180, _menu.item_count * 32 + 12)
	_menu.popup(Rect2i(Vector2i(mouse), menu_size))


func show_info(stack: ItemStack) -> void:
	_menu.hide()
	if stack != null and stack.item != null:
		if stack.item is WeaponData:
			_info.hide()
			_weapon_info.open(stack)
		else:
			_weapon_info.hide()
			_info.show_item(stack)


func close_all() -> void:
	_menu.hide()
	if _ammo_menu != null:
		_ammo_menu.hide()
	if _weapon_info != null:
		_weapon_info.hide()
	if _rename_dialog != null:
		_rename_dialog.hide()
	if _info.has_method("close"):
		_info.close()
	else:
		_info.hide()


func open_ammo_picker(stack: ItemStack, ammo_ids: Array[String], callback: Callable) -> void:
	if stack == null or stack.item == null or not (stack.item is WeaponData) or _ammo_menu == null:
		return
	_ammo_ids = ammo_ids.duplicate()
	_ammo_callback = callback
	_ammo_menu.clear()
	if _ammo_ids.is_empty():
		_ammo_menu.add_item("没有同口径弹药", 0)
		_ammo_menu.set_item_disabled(0, true)
	else:
		for i in range(_ammo_ids.size()):
			var ammo := ContentRegistry.get_item(_ammo_ids[i]) as AmmoData
			var name := ammo.display_name if ammo != null else _ammo_ids[i]
			if stack.weapon_state != null and stack.weapon_state.preferred_ammo_id == _ammo_ids[i]:
				name += "（当前）"
			_ammo_menu.add_item(name, i)
	_ammo_menu.popup_centered()
	_ammo_menu.position = Vector2i(400, 300)


func _on_ammo_selected(id: int) -> void:
	if id < 0 or id >= _ammo_ids.size():
		return
	if _ammo_callback.is_valid():
		_ammo_callback.call(_ammo_ids[id])


func prompt_rename(stack: ItemStack) -> void:
	if stack == null or not (stack.item is WeaponData) or _rename_dialog == null:
		return
	_rename_stack = stack
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	_rename_edit.text = stack.weapon_state.custom_name
	_rename_dialog.popup_centered(Vector2i(340, 120))
	_rename_edit.grab_focus()


func _on_rename_confirmed() -> void:
	if _rename_stack == null or _rename_stack.weapon_state == null:
		return
	_rename_stack.weapon_state.custom_name = _rename_edit.text.strip_edges()
	_rename_dialog.hide()
	if _callback.is_valid():
		_callback.call("rename_done", _rename_stack)


func _on_menu_id_pressed(id: int) -> void:
	var action := str(_menu.get_item_metadata(id))
	_menu.hide()
	if action == "view":
		show_info(_stack)
		return
	if action == "rename":
		prompt_rename(_stack)
		return
	if _callback.is_valid():
		_callback.call(action, _stack)
