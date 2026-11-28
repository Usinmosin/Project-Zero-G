extends Node3D

# 验证真实 Projectile 命中：弹孔、命中音效、呼啸声。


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
	cam.position = Vector3(0, 1.4, 3.6)
	cam.current = true
	add_child(cam)

	var wall := StaticBody3D.new()
	wall.collision_layer = 4
	wall.collision_mask = 0
	wall.position = Vector3(0, 1.5, -2.0)
	add_child(wall)
	var wall_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6, 3, 0.2)
	wall_mesh.mesh = box
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.25, 0.25, 0.28)
	wall_mesh.material_override = wm
	wall.add_child(wall_mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(6, 3, 0.2)
	shape.shape = box_shape
	wall.add_child(shape)

	var player := Node3D.new()
	player.add_to_group("player")
	player.position = Vector3(2.2, 1, 1.2)
	add_child(player)

	var bullet := (load("res://scenes/entities/projectile.tscn") as PackedScene).instantiate()
	add_child(bullet)
	bullet.global_position = Vector3(0, 1.5, 2.8)
	bullet.setup(
		Vector3(0, 0, -1),
		0.0,
		40.0,
		0.0,
		Vector3.ZERO,
		load("res://audio/sfx/bullet_whiz.mp3") as AudioStream,
		true,
		{},
		null,
		load("res://audio/sfx/impact_hard.wav") as AudioStream,
		load("res://audio/sfx/impact_flesh.wav") as AudioStream
	)
	await get_tree().create_timer(0.05).timeout
	if is_instance_valid(bullet):
		var whiz := bullet.get_node_or_null("WhizSound") as AudioStreamPlayer3D
		print("[shot] whiz_playing=", whiz.playing if whiz != null else false,
			" whiz_pos=", whiz.get_playback_position() if whiz != null else -1.0)
	else:
		print("[shot] bullet already hit")
	await get_tree().create_timer(0.4).timeout
	var sfx := AudioServer.get_bus_index("SFX")
	print("[shot] holes=", BulletHoles.get_active_count(),
		" impact_sfx=", get_tree().get_nodes_in_group("impact_sfx").size(),
		" bus_peak=", AudioServer.get_bus_peak_volume_left_db(sfx, 0))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("C:/Users/Pagliacci/AppData/Local/Temp/bullet_hole_single.png")
	get_tree().quit(0)
