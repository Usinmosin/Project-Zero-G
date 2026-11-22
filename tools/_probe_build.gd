extends SceneTree

func _initialize() -> void:
	var f := FileAccess.open("user://build_probe.txt", FileAccess.WRITE)
	var packed := load("res://scenes/maps/first_map.tscn") as PackedScene
	var scene = packed.instantiate()
	root.add_child(scene)
	var fm = scene.get_node("Map/FuncGodotMap")
	f.store_line("map_file=" + str(fm.local_map_file))
	f.store_line("verify=" + str(fm.verify()))
	f.store_line("children_before=" + str(fm.get_child_count()))
	fm.build()
	f.store_line("children_after=" + str(fm.get_child_count()))
	f.close()
	quit(0)