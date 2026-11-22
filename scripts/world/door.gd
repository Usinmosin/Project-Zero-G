class_name Door
extends AnimatableBody3D

# 可交互滑动门：E 开/关，沿本地 Y 轴滑入天花板。
# 场景原点在门底中心；缩放节点可以改门宽/门高。

@export var open_offset: Vector3 = Vector3(0, 3.0, 0)
@export var open_time: float = 0.6
@export var display_name: String = "门"
@export var starts_open: bool = false

var _closed_position: Vector3
var _open: bool = false
var _tween: Tween = null


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 20   # World(4) | Interactable(16)：能挡玩家，也能被 E 选中
	collision_mask = 0
	_closed_position = position
	_open = starts_open
	if _open:
		position = _closed_position + open_offset


func get_interact_label() -> String:
	return "%s %s" % ["关门" if _open else "开门", display_name]


func get_interact_position() -> Vector3:
	return global_position + Vector3.UP * 1.2


func interact() -> void:
	toggle()


func toggle() -> void:
	if _tween != null and _tween.is_valid() and _tween.is_running():
		return
	_open = not _open
	var target := _closed_position + (open_offset if _open else Vector3.ZERO)
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", target, open_time)
