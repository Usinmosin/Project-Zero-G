extends Node


func _ready() -> void:
	var menu := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	var sliders: Array[HSlider] = []
	_collect(menu, sliders)
	print("[settings] sliders=", sliders.size())
	for s in sliders:
		print("  slider min=", s.min_value, " max=", s.max_value, " value=", s.value)
	get_tree().quit(0)


func _collect(node: Node, out: Array[HSlider]) -> void:
	if node is HSlider:
		out.append(node)
	for child in node.get_children():
		_collect(child, out)
