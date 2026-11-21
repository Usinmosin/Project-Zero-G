class_name InfoPanelBase
extends CanvasLayer

# 二级信息面板的公共生命周期：
# - 关闭按钮接线
# - Esc / 关闭 / UiState 出栈
# - 清空容器
#
# 具体面板只负责自己的标题、内容和数据。


func _init_panel_base(close_button: Button = null) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if close_button != null and not close_button.pressed.is_connected(_on_base_close):
		close_button.pressed.connect(_on_base_close)
	hide()


func _on_base_close() -> void:
	close()


func close() -> void:
	close_panel()


func close_panel() -> void:
	hide()
	UiState.remove(self)


# 返回 true 表示事件已消费
func handle_cancel(event: InputEvent) -> bool:
	if visible and not UiState.is_raid() and event.is_action_pressed("ui_cancel"):
		close()
		return true
	return false


func _clear_children(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
