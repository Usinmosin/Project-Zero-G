extends SceneTree

# 把运行时生成的展示区烘焙成真正的场景文件，方便在编辑器里查看/选中/调整。
# 运行：Godot --headless --path . --script res://tools/bake_showcases.gd

const JOBS := [
	["res://scripts/world/material_showcase.gd", "MaterialShowcase", "res://scenes/world/showcase_materials.tscn"],
	["res://scripts/world/stair_showcase.gd", "StairShowcase", "res://scenes/world/showcase_stairs.tscn"],
]

const STAIR_VARIANTS := [
	["wood", "res://data/materials/kit/wood_plank.tres", 2, "res://scenes/world/stairs_wood_wall.tscn"],
	["concrete", "res://data/materials/kit/concrete_wall.tres", 3, "res://scenes/world/stairs_concrete_wall.tscn"],
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	for job in JOBS:
		await _bake(str(job[0]), str(job[1]), str(job[2]))
	for variant in STAIR_VARIANTS:
		await _bake_stairs(variant)
	quit(0)


func _bake(script_path: String, node_name: String, out_path: String) -> void:
	var script: Script = load(script_path)
	if script == null:
		push_error("找不到脚本: " + script_path)
		return
	var root := Node3D.new()
	root.name = node_name
	root.set_script(script)
	get_root().add_child(root)
	await process_frame
	await process_frame
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("打包失败 %s: %d" % [out_path, err])
		root.free()
		return
	err = ResourceSaver.save(packed, out_path)
	print("[bake] %s -> %s (%d 个子节点, err=%d)" % [node_name, out_path, _count(root), err])
	root.free()

func _bake_stairs(variant: Array) -> void:
	var packed_scene := load("res://scenes/world/stairs.tscn") as PackedScene
	var stairs := packed_scene.instantiate()
	stairs.name = "ModularStairs"
	stairs.style = ModularStairs.Style.RUST_METAL
	stairs.open_riser = true
	stairs.steps = 12
	stairs.rise = 0.18
	stairs.run = 0.30
	stairs.width = 1.4
	stairs.wall_sides = int(variant[2])
	stairs.wall_material = load(str(variant[1])) as Material
	get_root().add_child(stairs)
	await process_frame
	await process_frame
	_own(stairs, stairs)
	var packed := PackedScene.new()
	var err := packed.pack(stairs)
	if err == OK:
		err = ResourceSaver.save(packed, str(variant[3]))
	print("[bake] stairs_%s -> %s (err=%d)" % [variant[0], variant[3], err])
	stairs.free()

func _own(root: Node, node: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(root, child)


func _count(node: Node) -> int:
	var n := 0
	for child in node.get_children():
		n += 1 + _count(child)
	return n
