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
}

var _menu: PopupMenu
var _info = null
var _stack: ItemStack = null
var _callback: Callable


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
		_info.show_item(stack)


func close_all() -> void:
	_menu.hide()
	if _info.has_method("close"):
		_info.close()
	else:
		_info.hide()


func _on_menu_id_pressed(id: int) -> void:
	var action := str(_menu.get_item_metadata(id))
	_menu.hide()
	if action == "view":
		show_info(_stack)
		return
	if _callback.is_valid():
		_callback.call(action, _stack)
