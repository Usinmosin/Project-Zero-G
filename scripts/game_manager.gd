extends Node

# GameManager 挂在 Raid 场景（main.tscn）的子节点上，Process Mode = Always。
# Esc/Tab/F1 的界面开关由 UiState 统一处理；这里只接暂停菜单的请求。
# 死亡结算不在这里做：交给 RaidSession -> GameState.finish_raid() -> 结算界面。

@onready var _pause_menu: CanvasLayer = $"../PauseMenu"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if not EventBus.resume_requested.is_connected(_resume_game):
		EventBus.resume_requested.connect(_resume_game)
	if not EventBus.quit_requested.is_connected(_quit_game):
		EventBus.quit_requested.connect(_quit_game)


func _resume_game() -> void:
	_pause_menu.close()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_game() -> void:
	get_tree().quit()
