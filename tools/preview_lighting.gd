extends SceneTree

# 光照预览截图（只看效果，不进 docs 基线）：
#   lit_legacy.png        旧参数（高环境光）对照
#   lit_normal.png        当前环境资源
#   lit_muzzle_flash.png  枪口火光瞬间
#   lit_ward.png          另一个机位
# 运行（需要窗口，不要 --headless）：
#   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/preview_lighting.gd -- [场景] [输出目录]

const DEFAULT_SCENE := "res://scenes/maps/life_1.tscn"
const DEFAULT_OUT := "user://lighting_preview/"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path := str(args[0]) if args.size() > 0 else DEFAULT_SCENE
	var out_dir := str(args[1]) if args.size() > 1 else DEFAULT_OUT
	var keep_hud := args.size() > 2 and str(args[2]) == "hud"
	if not out_dir.ends_with("/"):
		out_dir += "/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var prefix := scene_path.get_file().get_basename()

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("场景加载失败: " + scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	get_root().add_child(scene)
	current_scene = scene
	await process_frame
	if not keep_hud:
		_hide_ui(scene)

	var world_env := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var env := world_env.environment if world_env != null else null
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D

	# 先把玩家相机让出来（hud 模式保留玩家视角）
	var player := scene.get_node_or_null("Player")
	var cam: Camera3D = null
	if player != null:
		var head_cam := player.get_node_or_null("Head/Camera3D") as Camera3D
		if head_cam != null:
			if keep_hud:
				cam = head_cam
			else:
				head_cam.current = false

	if cam == null:
		cam = Camera3D.new()
		cam.name = "PreviewCam"
		cam.fov = 78.0
		get_root().add_child(cam)
		cam.current = true
		cam.position = Vector3(-5.0, 1.65, 7.5)
		cam.look_at(Vector3(0.0, 1.5, -2.0))
	await process_frame

	# 旧参数对照：只改环境，不动灯
	if env != null:
		var saved := {
			"ambient": env.ambient_light_energy,
			"ambient_color": env.ambient_light_color,
			"glow": env.glow_enabled,
			"fog_energy": env.fog_light_energy,
			"fog_density": env.fog_density,
			"contrast": env.adjustment_contrast,
			"saturation": env.adjustment_saturation,
		}
		env.ambient_light_energy = 1.2
		env.ambient_light_color = Color(0.4, 0.44, 0.52)
		env.glow_enabled = false
		env.fog_light_energy = 0.8
		env.fog_density = 0.0025
		env.adjustment_contrast = 1.08
		env.adjustment_saturation = 1.06
		if sun != null:
			sun.light_energy = 0.7
		await process_frame
		await _shot(out_dir + prefix + "_lit_legacy.png")

		env.ambient_light_energy = saved["ambient"]
		env.ambient_light_color = saved["ambient_color"]
		env.glow_enabled = saved["glow"]
		env.fog_light_energy = saved["fog_energy"]
		env.fog_density = saved["fog_density"]
		env.adjustment_contrast = saved["contrast"]
		env.adjustment_saturation = saved["saturation"]
		if sun != null:
			sun.light_energy = 0.22
		await process_frame
	await _shot(out_dir + prefix + "_lit_normal.png")

	# 枪口火光：真实组件
	var flash := MuzzleFlashLight.new()
	scene.add_child(flash)
	flash.global_position = cam.global_position - cam.global_transform.basis.z * 1.1
	flash.flash(9.0, 8.5, Color(1.0, 0.72, 0.35, 1.0), 0.35)
	if flash._tween != null and flash._tween.is_valid():
		flash._tween.kill()
	flash.light_energy = 9.0
	await process_frame
	await process_frame
	print("[flash] in_tree=%s energy=%.2f range=%.1f pos=%s" % [
		str(flash.is_visible_in_tree()), flash.light_energy, flash.omni_range, str(flash.global_position)])
	await _shot(out_dir + prefix + "_lit_muzzle_flash.png")
	flash.queue_free()

	cam.position = Vector3(-14.5, 1.65, 2.0)
	cam.rotation_degrees = Vector3(0, 180, 0)
	await process_frame
	await _shot(out_dir + prefix + "_lit_ward.png")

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
