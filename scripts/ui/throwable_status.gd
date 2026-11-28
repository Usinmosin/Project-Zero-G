class_name ThrowableStatus
extends Control

# 手持投掷物 HUD。只监听 ThrowableHandController 的信号，不读背包/输入。

var _label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -210
	offset_right = 210
	offset_top = -112
	offset_bottom = -84
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	visible = false
	call_deferred("_connect_controller")


func _connect_controller() -> void:
	var hand := get_tree().get_first_node_in_group("throwable_hand_controller") as ThrowableHandController
	if hand == null:
		return
	hand.held_changed.connect(_on_held_changed)
	hand.count_changed.connect(_on_count_changed)
	if hand.is_holding():
		_on_held_changed(hand.held_stack())


func _on_held_changed(stack: ItemStack) -> void:
	if stack == null or stack.item == null:
		visible = false
		return
	visible = true
	_update_text(stack)


func _on_count_changed(stack: ItemStack) -> void:
	if visible:
		_update_text(stack)


func _update_text(stack: ItemStack) -> void:
	_label.text = "投掷物  %s  ×%d\n左键投掷 · 再按快捷键收起" % [stack.item.display_name, stack.count]
