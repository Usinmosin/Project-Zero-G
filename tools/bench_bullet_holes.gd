extends Node3D

# 弹孔性能测试：2080 Ti / 32G 本机跑 256~2048 个 MultiMesh 弹孔，记录平均帧时间与 draw call。


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.035, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	light.light_energy = 1.5
	add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.8, 3.5)
	cam.current = true
	add_child(cam)

	var wall := MeshInstance3D.new()
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(18, 9, 0.2)
	wall.mesh = wall_mesh
	wall.position = Vector3(0, 3.0, -3.0)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.28, 0.28, 0.3)
	wall.material_override = wall_mat
	add_child(wall)

	await get_tree().process_frame
	await get_tree().process_frame

	for count in [256, 512, 1024, 2048]:
		Settings.max_bullet_holes = count
		Settings.bullet_hole_settings_changed.emit()
		await get_tree().process_frame
		BulletHoles.clear_all()
		for i in count:
			var x := -8.0 + fmod(float(i) * 1.37, 16.0)
			var y := 0.08 + fmod(float(i) * 0.73, 8.5)
			BulletHoles.spawn(Vector3(x, y, -2.88), Vector3.BACK)
		await get_tree().create_timer(0.25).timeout

		var frames := 0
		var total := 0.0
		while total < 2.0:
			await get_tree().process_frame
			total += get_process_delta_time()
			frames += 1
		var avg_ms := total / maxf(float(frames), 1.0) * 1000.0
		print("[holes] count=", count, " frames=", frames, " avg_ms=%.3f" % avg_ms,
			" fps=%.1f" % (1000.0 / maxf(avg_ms, 0.001)),
			" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("C:/Users/Pagliacci/AppData/Local/Temp/bullet_holes_preview.png")
	get_tree().quit(0)
