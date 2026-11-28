class_name WeaponSlot
extends PanelContainer

# 基地/局内武器槽：0/1 长枪，2 手枪（标签带 pistol/手枪），3 近战。
# 单击已装备的槽位 = 卸下回仓库；从仓库/背包拖入 = 装备。

signal clicked(slot_index: int)
signal context_requested(slot_index: int)
signal drop_received(slot_index: int, data: Dictionary)
signal hotkey_requested(slot_index: int)

@export var slot_index: int = 0
@export var accepts_long: bool = true
@export var accepts_pistol: bool = false
@export var accepts_melee: bool = false
@export var hotkey_editable: bool = false

@onready var _name_label: Label = %NameLabel
@onready var _hint_label: Label = %HintLabel

var _stack: ItemStack = null
var _hotkey_button: Button = null
var _hotkey: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if hotkey_editable:
		_hotkey_button = Button.new()
		_hotkey_button.name = "HotkeyButton"
		_hotkey_button.custom_minimum_size = Vector2(0, 22)
		_hotkey_button.add_theme_font_size_override("font_size", 11)
		_hotkey_button.pressed.connect(func(): hotkey_requested.emit(slot_index))
		%NameLabel.get_parent().add_child(_hotkey_button)
		_update_hotkey_button()
	_update_visual()


func set_stack(stack: ItemStack) -> void:
	_stack = stack
	if is_node_ready():
		_update_visual()


func get_stack() -> ItemStack:
	return _stack


func set_hotkey(hotkey: int) -> void:
	_hotkey = hotkey
	_update_hotkey_button()


func _update_hotkey_button() -> void:
	if _hotkey_button == null:
		return
	_hotkey_button.text = "快捷键 %s" % ("-" if _hotkey < 0 else str(_hotkey))
	_hotkey_button.tooltip_text = "点击设置 1~0 快捷键"


func _update_visual() -> void:
	if _stack == null or _stack.item == null:
		_name_label.text = "空槽位"
		_hint_label.text = "长枪" if accepts_long else ("手枪" if accepts_pistol else ("近战" if accepts_melee else "空"))
		modulate = Color(1, 1, 1, 0.55)
		tooltip_text = ""
		return

	modulate = Color.WHITE
	_name_label.text = _stack.get_display_name()
	tooltip_text = "单击卸下；右键：卸下/查看/丢弃"
	var wd := _stack.item as WeaponData
	if wd == null:
		_hint_label.text = "类型错误"
		return
	if wd.is_melee():
		if wd.is_tool() and not wd.tool_usable_as_weapon():
			_hint_label.text = "工具 · 不能当武器"
		else:
			_hint_label.text = "近战 · 伤害 %.0f · 范围 %.1f" % [wd.melee_damage, wd.melee_range]
		return
	var mag := 0
	if _stack.weapon_state != null:
		mag = _stack.weapon_state.magazine_ammo
	_hint_label.text = "口径 %s · 弹匣 %d/%d" % [wd.caliber, mag, wd.max_ammo]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			clicked.emit(slot_index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			context_requested.emit(slot_index)
			accept_event()


# ==================== 拖拽 ====================
func _get_drag_data(_at_position: Vector2) -> Variant:
	if _stack == null or _stack.item == null:
		return null
	var preview := Label.new()
	preview.text = "  %s  " % _stack.get_display_name()
	preview.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	set_drag_preview(preview)
	return {"source": "slot%d" % slot_index, "index": slot_index, "stack": _stack}


# ==================== 拖拽目标 ====================
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var stack = data.get("stack")
	if stack == null or not (stack is ItemStack) or stack.item == null:
		return false
	if not (stack.item is WeaponData):
		return false
	var wd := stack.item as WeaponData
	return AttachmentService.can_equip_to_slot(wd, slot_index, stack.weapon_state)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_received.emit(slot_index, data)
