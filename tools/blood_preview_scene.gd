extends Node3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.035, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.46, 0.52)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light := OmniLight3D.new()
	light.position = Vector3(2, 3.5, 3)
	light.omni_range = 8.0
	light.light_energy = 5.0
	add_child(light)

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 0.1, 6)
	floor_mesh.mesh = bm
	floor_mesh.position = Vector3(0, -0.05, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.22, 0.22, 0.24)
	floor_mesh.material_override = fm
	floor_body.add_child(floor_mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 0.1, 6)
	shape.shape = box
	floor_body.add_child(shape)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 3.2)
	cam.current = true
	add_child(cam)

	var enemy := (load("res://scenes/entities/enemy.tscn") as PackedScene).instantiate()
	enemy.enemy_data = load("res://data/enemies/melee_scav.tres")
	add_child(enemy)
	enemy.global_position = Vector3(0, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	enemy.take_damage(1.0, Vector3(0, 0.65, 0.1), Vector3(0, 0, -1))
	await get_tree().create_timer(0.16).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("C:/Users/Pagliacci/AppData/Local/Temp/blood_hybrid_early.png")
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("C:/Users/Pagliacci/AppData/Local/Temp/blood_hybrid_late.png")
	print("saved blood_hybrid_early/late")
	get_tree().quit(0)
