extends Node3D

# 第一次运行/没在编辑器点 Build Map 时，运行时自动构建 FuncGodot 地图。
# 编辑器里点过 Build Map 并保存后，FuncGodotMap 已有子节点，这里不会重复构建。

@export var auto_build: bool = true


func _ready() -> void:
	if not auto_build:
		return
	var map := get_node_or_null("Map/FuncGodotMap")
	if map != null and map.get_child_count() == 0 and map.has_method("build"):
		map.build()
