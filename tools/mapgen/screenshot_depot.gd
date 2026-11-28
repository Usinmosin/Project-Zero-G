extends SceneTree

const OUT_DIR := "res://docs/设计图/"


func _initialize() -> void:
	call_deferred("_run")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	print("[shot] ", name, " -> ", img.save_png(OUT_DIR + name))


func _run() -> void:
	var scene := (load("res://scenes/maps/depot_1.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame

	var ui := scene.get_node_or_null("RaidUI")
	if ui != null:
		for c in ui.get_children():
			if c is CanvasLayer or c is Control:
				c.visible = false
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = false
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:
		we.environment.ambient_light_energy = 0.9
	var player := scene.get_node_or_null("Player")
	if player != null:
		var pcam := player.get_node_or_null("Camera3D") as Camera3D
		if pcam != null:
			pcam.current = false
	var ceilings := scene.get_node_or_null("Map/Architecture/Ceilings")
	if ceilings != null:
		ceilings.visible = false

	var cam := Camera3D.new()
	cam.name = "PlanCam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 62.0
	cam.position = Vector3(0, 80, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	get_root().add_child(cam)
	cam.current = true
	await process_frame
	await _shot("depot_1_top.png")

	ceilings.visible = true
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 80.0
	cam.position = Vector3(0, 4.6, -7)
	cam.rotation_degrees = Vector3(0, 180, 0)
	await process_frame
	await _shot("depot_1_yard.png")

	cam.position = Vector3(-36, 1.7, 24)
	cam.rotation_degrees = Vector3(0, -55, 0)
	await process_frame
	await _shot("depot_1_dock.png")

	cam.position = Vector3(0, 1.7, -16)
	cam.rotation_degrees = Vector3(0, 0, 0)
	await process_frame
	await _shot("depot_1_warehouse.png")

	quit(0)
