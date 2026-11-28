class_name ThrowableHandController
extends Node

# 手持投掷物状态。只负责“拿起/收起/投出”，不处理输入和 UI。
# 输入由 WeaponInputControl 调用，快捷栏由 QuickUseBar 调用，视觉由 HeldThrowableView 监听。

signal held_changed(stack: ItemStack)
signal count_changed(stack: ItemStack)

var _player: Node = null
var _stack: ItemStack = null


func _ready() -> void:
	add_to_group("throwable_hand_controller")
	_player = get_parent()
	set_process(false)


func is_holding() -> bool:
	return _stack != null


func held_stack() -> ItemStack:
	return _stack


func held_data() -> ThrowableData:
	return _stack.item as ThrowableData if _stack != null else null


func hold(stack: ItemStack) -> String:
	if stack == null or not (stack.item is ThrowableData):
		return ""
	if _player == null or _player.inventory == null:
		return ""
	if _player.inventory.items.find(stack) < 0 or stack.count <= 0:
		return ""
	if _stack == stack:
		return ""
	_stack = stack
	set_process(true)
	held_changed.emit(_stack)
	return "已拿起 %s，左键投掷" % stack.item.display_name


func release() -> void:
	if _stack == null:
		return
	_stack = null
	set_process(false)
	held_changed.emit(null)


func toggle_hold(stack: ItemStack) -> String:
	if _stack == stack:
		var name := _stack.item.display_name if _stack != null and _stack.item != null else "投掷物"
		release()
		return "已收起 %s" % name
	return hold(stack)


func throw_held() -> String:
	if _stack == null:
		return ""
	if _player == null or _player.inventory == null or _player.inventory.items.find(_stack) < 0 or _stack.count <= 0:
		release()
		return ""
	var message := ThrowableService.throw_from(_player, _stack)
	if message == "":
		return ""
	if _stack == null or _stack.count <= 0 or _player.inventory.items.find(_stack) < 0:
		release()
	else:
		count_changed.emit(_stack)
	return message


func _process(_delta: float) -> void:
	if _stack == null:
		set_process(false)
		return
	if _player == null or _player.inventory == null or _player.inventory.items.find(_stack) < 0 or _stack.count <= 0:
		release()
