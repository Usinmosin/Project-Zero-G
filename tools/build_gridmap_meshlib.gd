extends SceneTree

# 命令行生成 MeshLibrary（不需要打开编辑器）：
#   Godot --headless --path <项目目录> --script res://tools/build_gridmap_meshlib.gd
# 也可以在编辑器里用 addons/gridmap_tools 的停靠面板生成。

const Builder := preload("res://addons/gridmap_tools/mesh_library_builder.gd")
const PALETTE := "res://scenes/map_kit/space_station_palette.tscn"
const OUTPUT := "res://data/gridmap/space_station_meshlib.tres"


func _initialize() -> void:
	var lines: Array = Builder.build_from_scene(PALETTE, OUTPUT)
	for line in lines:
		print(line)
	quit(0 if ResourceLoader.exists(OUTPUT) else 1)
