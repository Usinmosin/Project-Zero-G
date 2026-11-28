extends SceneTree

# 弹孔贴图预览：把弹孔打在真实墙面材质上，近距离 + 中距离各截一张。
# 运行（需要窗口，不要 --headless）：
#   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/preview_bullet_holes.gd -- [输出目录]

const DEFAULT_OUT := "user://bullet_holes_preview/"
const WALL_MATERIAL := "res://data/materials/surfaces/wall_panel64.tres"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := str(args[0]) if args.size() > 0 else DEFAULT_OUT
	if not out_dir.ends_with("/"):
		out_dir += "/"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var root := Node3D.new()
	root.name = "BulletHolePreview"
	get_root().add_child(root)
	current_scene = root

	# 用真实关卡环境，弹孔看起来才和游戏里一致
	var env := load("res://data/environment/raid_env.tres") as Environment
	if env != null:
		var we := WorldEnvironment.new()
		we.environment = env
		root.add_child(we)

	# 一盏暖色壁灯，模拟关卡里的光池
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-1.6, 2.2, -1.2)
	lamp.omni_range = 7.0
	lamp.light_energy = 3.0
	lamp.light_color = Color(1.0, 0.78, 0.52)
	root.add_child(lamp)

	var wall := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(10, 6, 0.2)
	wall.mesh = mesh
	wall.position = Vector3(0, 3.0, -3.0)
	var mat := load(WALL_MATERIAL) as Material
	if mat != null:
		wall.material_override = mat
	root.add_child(wall)

	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.current = true
	root.add_child(cam)

	await process_frame
	await process_frame

	# autoload 在 --script 模式下要按名字取，不能直接写全局标识符
	var holes = get_root().get_node_or_null("BulletHoles")
	if holes == null:
		push_error("找不到 BulletHoles autoload")
		quit(1)
		return

	# 三组弹孔：密集扫射 / 单发 / 远处一组
	for i in 14:
		var x := -0.85 + fmod(float(i) * 0.31, 1.7)
		var y := 1.35 + fmod(float(i) * 0.21, 0.85)
		holes.spawn(Vector3(x, y, -2.885), Vector3.BACK)
	for i in 3:
		holes.spawn(Vector3(0.9 + float(i) * 0.22, 1.6 - float(i) * 0.1, -2.885), Vector3.BACK)
	for i in 6:
		holes.spawn(Vector3(2.2 + fmod(float(i) * 0.34, 1.2), 2.4 + fmod(float(i) * 0.27, 0.6), -2.885), Vector3.BACK)

	# 近距离
	cam.position = Vector3(0.0, 1.7, -1.55)
	cam.look_at(Vector3(0.0, 1.62, -2.9))
	await process_frame
	await _shot(out_dir + "holes_close.png")

	# 中距离（正常交火距离）
	cam.position = Vector3(0.6, 1.75, 0.9)
	cam.look_at(Vector3(0.4, 1.9, -2.9))
	await process_frame
	await _shot(out_dir + "holes_mid.png")

	# 开火火光下的弹孔
	var flash := MuzzleFlashLight.new()
	root.add_child(flash)
	flash.global_position = Vector3(0.3, 1.5, -1.2)
	flash.flash(9.0, 8.0, Color(1.0, 0.72, 0.35, 1.0), 0.3)
	if flash._tween != null and flash._tween.is_valid():
		flash._tween.kill()
	flash.light_energy = 9.0
	await process_frame
	await _shot(out_dir + "holes_flash.png")

	quit(0)


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var err := img.save_png(path)
	print("[shot] ", path, " -> ", err)
