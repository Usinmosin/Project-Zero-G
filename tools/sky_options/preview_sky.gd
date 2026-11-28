extends SceneTree

# 天空盒火星风格预览：A 像素哈勃 / B 手绘 / C Doom 像素 / D Quake 风
# Godot --path . --script res://tools/sky_options/preview_sky.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/sky_options/preview_sky.gdshader")
	mat.set_shader_parameter("planet_direction", Vector3(0.25, 0, -0.968))
	mat.set_shader_parameter("planet_size", 0.5)
	mat.set_shader_parameter("planet_uv_center", Vector2(0.5, 0.5))
	mat.set_shader_parameter("planet_uv_radius", 0.468)
	mat.set_shader_parameter("planet_texture_brightness", 1.06)
	mat.set_shader_parameter("sun_direction", Vector3(-0.45, 0.35, -0.82))
	mat.set_shader_parameter("deep_space_color", Color(0.0015, 0.002, 0.004))
	mat.set_shader_parameter("horizon_color", Color(0.006, 0.009, 0.016))
	sky.sky_material = mat
	env.sky = sky

	var we := WorldEnvironment.new()
	we.environment = env
	get_root().add_child(we)

	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3.ZERO, Vector3(0.25, 0, -0.968) * 10.0, Vector3.UP)
	cam.current = true
	get_root().add_child(cam)

	var options := [
		{
			"name": "a_pixel_hubble",
			"tex": "res://tools/sky_options/mars_pixel.png",
			"tint": Color(1.08, 0.94, 0.82),
			"atmo": 0.32,
			"stars": 0.45,
			"nebula": 0.08,
			"planet_posterize": 0.0,
			"final_posterize": 0.0,
			"atmo_color": Color(0.9, 0.58, 0.38),
			"sun": Vector3(-0.45, 0.35, -0.82),
		},
		{
			"name": "b_hand_paint",
			"tex": "res://tools/sky_options/mars_paint.png",
			"tint": Color(1.05, 0.88, 0.72),
			"atmo": 0.4,
			"stars": 0.25,
			"nebula": 0.04,
			"planet_posterize": 0.0,
			"final_posterize": 0.0,
			"atmo_color": Color(0.95, 0.55, 0.3),
			"sun": Vector3(-0.45, 0.35, -0.82),
		},
		{
			"name": "c_doom_pixel",
			"tex": "res://tools/sky_options/mars_doom.png",
			"tint": Color(1.0, 0.86, 0.68),
			"atmo": 0.18,
			"stars": 0.14,
			"nebula": 0.0,
			"planet_posterize": 0.0,
			"final_posterize": 0.0,
			"atmo_color": Color(0.8, 0.35, 0.16),
			"sun": Vector3(0.25, 0.05, -0.968),
		},
		{
			"name": "d_quake_color",
			"tex": "res://tools/sky_options/mars_pixel.png",
			"tint": Color(1.3, 0.78, 0.58),
			"atmo": 0.8,
			"stars": 0.7,
			"nebula": 0.32,
			"planet_posterize": 0.0,
			"final_posterize": 0.0,
			"atmo_color": Color(1.0, 0.42, 0.18),
			"sun": Vector3(-0.45, 0.35, -0.82),
		},
	]

	for opt in options:
		mat.set_shader_parameter("planet_texture", load(opt["tex"]))
		mat.set_shader_parameter("planet_tint", opt["tint"])
		mat.set_shader_parameter("planet_atmosphere_strength", opt["atmo"])
		mat.set_shader_parameter("planet_atmosphere_color", opt["atmo_color"])
		mat.set_shader_parameter("star_density", opt["stars"])
		mat.set_shader_parameter("nebula_strength", opt["nebula"])
		mat.set_shader_parameter("planet_posterize", opt["planet_posterize"])
		mat.set_shader_parameter("final_posterize", opt["final_posterize"])
		mat.set_shader_parameter("sun_direction", opt["sun"])
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := get_root().get_texture().get_image()
		var path := "C:/Users/Pagliacci/AppData/Local/Temp/sky_" + str(opt["name"]) + ".png"
		img.save_png(path)
		print("[sky] ", opt["name"], " -> ", path)
	quit(0)
