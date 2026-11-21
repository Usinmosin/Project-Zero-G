extends SceneTree

# 一次性工具：把 UiSkin.build_theme() 生成并保存成 res://ui/game_theme.tres
# 用法（在测试副本里跑）：godot --headless --path <project> --script res://tools/make_ui_theme.gd
# 生成后把 ui/game_theme.tres 拷回正式项目，并在 project.godot 里设 gui/theme/custom。

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://ui")
	var theme := UiSkin.build_theme()
	var err := ResourceSaver.save(theme, "res://ui/game_theme.tres")
	print("[THEME] save err=", err)
	quit()
