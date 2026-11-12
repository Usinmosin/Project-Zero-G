extends CanvasLayer

# Raid 结算界面：撤离成功 / 阵亡 / 超时 / 放弃都用它。
# 由 RaidSession 在档案提交或回滚完成后调用。

@onready var _title: Label = %TitleLabel
@onready var _reason: Label = %ReasonLabel
@onready var _detail: Label = %DetailLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("raid_result")
	hide()
	%BaseButton.pressed.connect(_return_to_base)
	%QuitButton.pressed.connect(_quit_game)


func show_result(success: bool, reason: String, summary: Dictionary) -> void:
	_title.text = "撤离成功" if success else "行动失败"
	_title.add_theme_color_override(
		"font_color",
		Color(0.45, 0.95, 0.55) if success else Color(1.0, 0.42, 0.38)
	)
	_reason.text = reason

	var kills := int(summary.get("kills", 0))
	if success:
		_detail.text = "带出物资 %d 件 · 估值 ¥%d\n撤离津贴 +¥%d · 资金 ¥%d\n击杀 %d 人\n累计撤离 %d 次" % [
			int(summary.get("items", 0)),
			int(summary.get("value", 0)),
			int(summary.get("bonus", 0)),
			int(summary.get("currency", 0)),
			kills,
			int(summary.get("extractions", 0)),
		]
	else:
		_detail.text = "本次行动中获得的物资已丢失\n资金 ¥%d\n击杀 %d 人\n装备与仓库已恢复到进图前的状态" % [
			int(summary.get("currency", 0)),
			kills,
		]

	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _return_to_base() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneManager.change_scene("res://scenes/base.tscn")


func _quit_game() -> void:
	get_tree().quit()
