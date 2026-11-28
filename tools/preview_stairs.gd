extends SceneTree

# 楼梯展示区截图：整体 + 木梯近景 + 锈铁梯近景 + 从平台回看。
# 运行（需要窗口）：
#   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/preview_stairs.gd -- [输出目录]

const SCENE := "res://scenes/main.tscn"
const DEFAULT_OUT := "user://stairs_preview/"

const SHOTS := [
	{"name": "stairs_overview", "pos": Vector3(-11.7, 2.2, 7.0), "look": Vector3(-11.7, 1.7, 15.2), "fov": 74.0},
	{"name": "stairs_metal_wood", "pos": Vector3(-15.0, 1.65, 8.2), "look": Vector3(-15.0, 1.5, 14.2), "fov": 66.0},
	{"name": "stairs_metal_concrete", "pos": Vector3(-8.4, 1.65, 8.2), "look": Vector3(-8.4, 1.5, 14.2), "fov": 66.0},
	{"name": "stairs_under", "pos": Vector3(-15.0, 0.45, 13.6), "look": Vector3(-15.0, 1.4, 16.2), "fov": 72.0},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := str(args[0]) if args.size() > 0 else DEFAULT_OUT
	if not out_dir.ends_with("/"):
		out_dir += "/"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var packed := load(SCENE) as PackedScene
	if packed == null:
		push_error("场景加载失败: " + SCENE)
		quit(1)
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	current_scene = scene
	await process_frame

	_hide_ui(scene)
	# 只留楼梯展区和环境
	for hidden in ["Map/Ground", "Map/Wall", "Map/Wall2", "Map/TacticalArena", "Map/CrouchTest",
			"MaterialShowcase", "EnemyShowcase", "LootTest", "GroundLoot", "Enemies", "ExtractionZone"]:
		var node := scene.get_node_or_null(hidden)
		if node is Node3D:
			node.visible = false

	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment.duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.02, 0.03)
		we.environment = env

	var player := scene.get_node_or_null("Player")
	if player != null:
		var head_cam := player.get_node_or_null("Head/Camera3D") as Camera3D
		if head_cam != null:
			head_cam.current = false

	var cam := Camera3D.new()
	cam.name = "StairsCam"
	get_root().add_child(cam)
	cam.current = true
	for shot in SHOTS:
		cam.fov = float(shot["fov"])
		cam.global_position = shot["pos"]
		cam.look_at(shot["look"])
		await process_frame
		await _shot(out_dir + str(shot["name"]) + ".png")
	quit(0)


func _hide_ui(root: Node) -> void:
	for child in root.get_children():
		if child is CanvasLayer or child is Control:
			child.visible = false
		_hide_ui(child)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var err := img.save_png(path)
	print("[shot] ", path, " -> ", err)
