extends SceneTree

# 一次性验收：检查 FuncGodot 项目资源与本地配置是否能正常读取。

func _init() -> void:
	var map_settings := load("res://data/func_godot/project_zero_g_map_settings.tres") as FuncGodotMapSettings
	var fgd := load("res://data/func_godot/project_zero_g_fgd.tres") as FuncGodotFGDFile
	var game_config := load("res://data/func_godot/project_zero_g_trenchbroom.tres") as TrenchBroomGameConfig

	print("[CHECK] map_settings=", map_settings != null)
	if map_settings != null:
		print("[CHECK] scale=", map_settings.inverse_scale_factor, " tex=", map_settings.base_texture_dir, " fgd=", map_settings.entity_fgd != null)
	print("[CHECK] fgd=", fgd != null)
	if fgd != null:
		print("[CHECK] fgd_name=", fgd.fgd_name, " defs=", fgd.entity_definitions.size())
	print("[CHECK] game_config=", game_config != null)
	if game_config != null:
		print("[CHECK] game=", game_config.game_name, " fgd_file=", game_config.fgd_file != null, " formats=", game_config.map_formats)

	var folder := str(FuncGodotLocalConfig.get_setting(FuncGodotLocalConfig.PROPERTY.TRENCHBROOM_GAME_CONFIG_FOLDER))
	var game_path := str(FuncGodotLocalConfig.get_setting(FuncGodotLocalConfig.PROPERTY.MAP_EDITOR_GAME_PATH))
	print("[CHECK] tb_games=", folder)
	print("[CHECK] game_path=", game_path)
	print("[CHECK] cfg_exists=", FileAccess.file_exists("D:/TrenchBroom/games/ProjectZeroG/GameConfig.cfg"))
	quit()
