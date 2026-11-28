extends SceneTree

# 生活区白模截图：俯视平面 + 三个室内视角。
# 运行（需要窗口，不要 --headless）：
#   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/mapgen/screenshot_life.gd

const OUT_DIR := "res://docs/设计图/"


func _initialize() -> void:
	call_deferred("_run")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var path := OUT_DIR + name
	var err := img.save_png(path)
	print("[shot] ", path, " -> ", err)


func _run() -> void:
	var scene := (load("res://scenes/maps/life_1.tscn") as PackedScene).instantiate()
	get_root().add_child(scene)
	await process_frame

	# 关掉 UI、玩家视角、太阳阴影，便于看结构
	var ui := scene.get_node_or_null("RaidUI")
	if ui != null:
		for c in ui.get_children():
			if c is CanvasLayer:
				c.visible = false
			elif c is Control:
				c.visible = false
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = false
	var env := (scene.get_node_or_null("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_energy = 0.9

	var player := scene.get_node_or_null("Player")
	if player != null:
		var pcam := player.get_node_or_null("Camera3D") as Camera3D
		if pcam != null:
			pcam.current = false

	var enemies := scene.get_node_or_null("Enemies")
	if enemies != null:
		enemies.visible = false

	var ceilings := scene.get_node_or_null("Map/Architecture/Ceilings")
	if ceilings != null:
		ceilings.visible = false

	# 1) 俯视
	var cam := Camera3D.new()
	cam.name = "PlanCam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 52.0
	cam.position = Vector3(0, 60, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	get_root().add_child(cam)
	cam.current = true
	await process_frame
	await _shot("life_1_top.png")

	# 2) 广场
	ceilings.visible = true
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 78.0
	cam.position = Vector3(-5.0, 1.65, 7.5)
	cam.look_at(Vector3(0, 1.5, -2.0))
	await process_frame
	await _shot("life_1_plaza.png")

	# 3) 接驳口出生点
	cam.position = Vector3(-26.5, 1.65, 18.0)
	cam.rotation_degrees = Vector3(0, -80, 0)
	await process_frame
	await _shot("life_1_dock.png")

	# 4) 食堂/宿舍方向
	cam.position = Vector3(-14.5, 1.65, 2.0)
	cam.rotation_degrees = Vector3(0, 180, 0)
	await process_frame
	await _shot("life_1_ward.png")

	quit(0)
