extends Node3D

# 第一人称手持投掷物预览。


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.04, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8, 0.1, 8)
	floor_mesh.mesh = box
	floor_mesh.position = Vector3(0, -1.0, -3)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.22)
	floor_mesh.material_override = fm
	add_child(floor_mesh)

	var player := (load("res://scenes/entities/player.tscn") as PackedScene).instantiate()
	add_child(player)
	player.global_position = Vector3(0, 0, 0)
	await get_tree().process_frame

	var stack := ItemStack.new()
	stack.item = load("res://data/items/throwables/type67_grenade.tres")
	stack.count = 2
	player.inventory.items.append(stack)
	var hand := player.get_node("ThrowableHandController") as ThrowableHandController
	hand.hold(stack)

	var cam := player.get_node("Head/Camera3D") as Camera3D
	cam.current = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/doomlike/Project Zero-G/docs/设计图/held_throwable.png")
	print("saved held throwable")
	get_tree().quit(0)
