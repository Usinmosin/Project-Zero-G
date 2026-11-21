class_name GearPartView
extends PanelContainer

# 基地装备栏里的一个身体部位（头/躯干/手臂/腿/脚/手）。
# 卡片上显示"穿了几层 + 该部位总累赘"，下面每件衣服是一行（层）：
#   悬停看名字/属性、左键拖动、双击卸下、右键打开菜单。
# 也可以把仓库/背包里的衣服直接拖到部位卡片上（按 gear_slot 自动进对应槽）。

signal layer_activated(slot_id: String)
signal layer_context(slot_id: String)
signal drop_received(part_id: String, data: Dictionary)

const PART_LABELS := {
	"head": "头部",
	"torso": "躯干",
	"arms": "手臂",
	"legs": "腿部",
	"feet": "脚部",
	"hands": "手部",
}

var part_id: String = ""

@onready var _part_label: Label = %PartName
@onready var _layer_count: Label = %LayerCount
@onready var _encumbrance: Label = %Encumbrance
@onready var _list: VBoxContainer = %LayerList
@onready var _empty: Label = %Empty


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(pid: String) -> void:
	part_id = pid
	if _part_label != null:
		_part_label.text = PART_LABELS.get(pid, pid)


func set_layers(entries: Array, total_encumbrance: int) -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	for entry in entries:
		var chip := GearLayerChip.new()
		_list.add_child(chip)
		chip.setup(str(entry.get("slot_id", "")), entry.get("stack") as ItemStack)
		chip.activated.connect(_on_layer_activated)
		chip.context_requested.connect(_on_layer_context)

	_layer_count.text = "%d 层" % entries.size()
	_layer_count.add_theme_color_override(
		"font_color",
		Color(1.0, 0.85, 0.5) if not entries.is_empty() else Color(0.55, 0.6, 0.68)
	)
	_encumbrance.text = "累赘 %d" % total_encumbrance
	var enc_color := Color(0.55, 0.6, 0.68)
	if total_encumbrance >= 8:
		enc_color = Color(1.0, 0.42, 0.36)
	elif total_encumbrance >= 4:
		enc_color = Color(0.93, 0.75, 0.35)
	_encumbrance.add_theme_color_override("font_color", enc_color)
	_empty.visible = entries.is_empty()
	_list.visible = not entries.is_empty()


func _on_layer_activated(slot_id: String) -> void:
	layer_activated.emit(slot_id)


func _on_layer_context(slot_id: String) -> void:
	layer_context.emit(slot_id)


# ==================== 拖入装备 ====================
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if str(data.get("source", "")) == "gear":
		return false
	var stack = data.get("stack")
	if not (stack is ItemStack) or stack.item == null:
		return false
	var gear := stack.item as GearData
	return gear != null and gear.covers_display_part(part_id)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	drop_received.emit(part_id, data)
