extends SceneTree

# 一次性工具：导出项目 FGD + TrenchBroom GameConfig 到本地配置的 games 目录。
# 用法：godot --headless --path <项目> --script res://tools/export_func_godot_config.gd

func _init() -> void:
	var config := load("res://data/func_godot/project_zero_g_trenchbroom.tres") as TrenchBroomGameConfig
	if config == null:
		printerr("找不到 TrenchBroomGameConfig")
		quit(1)
		return
	print("[FuncGodot] 导出游戏配置：", config.game_name)
	config.export_file()
	var folder := str(FuncGodotLocalConfig.get_setting(FuncGodotLocalConfig.PROPERTY.TRENCHBROOM_GAME_CONFIG_FOLDER))
	print("[FuncGodot] 目标目录：", folder)
	quit()
