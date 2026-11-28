extends SceneTree

# 材质展示区截图：整体一排 + 几个近景，方便挑材质。
# 运行（需要窗口）：
#   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/preview_material_showcase.gd -- [输出目录]

const SCENE := "res://scenes/main.tscn"
const DEFAULT_OUT := "user://material_showcase/"

const SHOTS := [
	{"name": "overview", "pos": Vector3(16.2, 4.6, 27.5), "look": Vector3(16.2, 0.9, 19.0), "fov": 74.0},
	{"name": "close_a_doom_base", "pos": Vector3(8.0, 1.55, 21.7), "look": Vector3(8.0, 1.5, 19.0), "fov": 58.0},
	{"name": "close_b_q3_rust", "pos": Vector3(11.3, 1.55, 21.7), "look": Vector3(11.3, 1.5, 19.0), "fov": 58.0},
	{"name": "close_c_q3_blue", "pos": Vector3(14.6, 1.55, 21.7), "look": Vector3(14.6, 1.5, 19.0), "fov": 58.0},
	{"name": "close_d_doom_toxic", "pos": Vector3(17.9, 1.55, 21.7), "look": Vector3(17.9, 1.5, 19.0), "fov": 58.0},
	{"name": "close_e_quake_stone", "pos": Vector3(21.2, 1.55, 21.7), "look": Vector3(21.2, 1.5, 19.0), "fov": 58.0},
	{"name": "close_f_doom_marble", "pos": Vector3(24.5, 1.55, 21.7), "look": Vector3(24.5, 1.5, 19.0), "fov": 58.0},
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
	await process_frame

	# 关 UI，保留场景光照
	_hide_ui(scene)
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment.duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.02, 0.03)
		we.environment = env
	# 只留材质展位，其余灰模内容藏掉（只影响截图，不改场景）
	for hidden in ["Map/Ground", "Map/Wall", "Map/Wall2", "Map/TacticalArena", "Map/CrouchTest", "EnemyShowcase", "LootTest", "GroundLoot", "Enemies"]:
		var node = scene.get_node_or_null(hidden)
		if node is Node3D:
			node.visible = false
	var player := scene.get_node_or_null("Player")
	if player != null:
		var head_cam := player.get_node_or_null("Head/Camera3D") as Camera3D
		if head_cam != null:
			head_cam.current = false

	var cam := Camera3D.new()
	cam.name = "ShowcaseCam"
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
