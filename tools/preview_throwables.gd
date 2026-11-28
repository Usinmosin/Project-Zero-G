extends Node3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.04, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.3, 3.2)
	add_child(cam)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.current = true

	var light := OmniLight3D.new()
	light.position = Vector3(2, 3, 3)
	light.omni_range = 8
	light.light_energy = 4
	add_child(light)

	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8, 0.1, 8)
	floor_mesh.mesh = box
	floor_mesh.position = Vector3(0, -0.05, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.22, 0.22, 0.24)
	floor_mesh.material_override = fm
	add_child(floor_mesh)

	var data_list := [
		load("res://data/items/throwables/type67_grenade.tres"),
		load("res://data/items/throwables/he_grenade.tres"),
		load("res://data/items/throwables/emp_grenade.tres"),
	]
	for i in data_list.size():
		var grenade := (load("res://scenes/items/thrown_grenade.tscn") as PackedScene).instantiate() as ThrownGrenade
		add_child(grenade)
		grenade.global_position = Vector3((i - 1) * 1.0, 0.35, 0)
		grenade.setup(data_list[i], Vector3.ZERO, null)

	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/doomlike/Project Zero-G/docs/设计图/throwables_preview.png")

	var effect := (load("res://scenes/effects/explosion.tscn") as PackedScene).instantiate()
	add_child(effect)
	effect.global_position = Vector3(0, 0.5, 0)
	effect.setup(Color(1.0, 0.45, 0.15), 1.2)
	await get_tree().create_timer(0.12).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/doomlike/Project Zero-G/docs/设计图/explosion_preview.png")
	print("saved throwable/explosion preview")
	get_tree().quit(0)
