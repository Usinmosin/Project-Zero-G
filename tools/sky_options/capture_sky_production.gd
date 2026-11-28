extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = load("res://data/sky/space_sky.tres") as Sky
	var we := WorldEnvironment.new()
	we.environment = env
	get_root().add_child(we)

	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3.ZERO, Vector3(0.25, 0, -0.968) * 10.0, Vector3.UP)
	cam.current = true
	get_root().add_child(cam)

	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var path := "D:/doomlike/Project Zero-G/docs/设计图/sky_dark_red.png"
	img.save_png(path)
	print("saved ", path)
	quit(0)
