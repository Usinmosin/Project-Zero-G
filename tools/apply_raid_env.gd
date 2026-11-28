extends SceneTree

# 把手工维护的地图场景接到共享环境资源 data/environment/raid_env.tres。
# 当前项目只剩 main.tscn 和地图模板，两者都在下面的列表里。
# 运行（headless 即可）：
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/apply_raid_env.gd

const ENV_PATH := "res://data/environment/raid_env.tres"
const SCENES := [
	"res://scenes/main.tscn",
	"res://scenes/maps/templates/map_template.tscn",
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var env := load(ENV_PATH) as Environment
	if env == null:
		push_error("[env] 找不到 " + ENV_PATH)
		quit(1)
		return
	for path in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			print("[env] 跳过（不是场景）: ", path)
			continue
		var root := packed.instantiate()
		var we := root.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we == null:
			we = WorldEnvironment.new()
			we.name = "WorldEnvironment"
			root.add_child(we)
			we.owner = root
		we.environment = env

		# 太阳只留冷色轮廓光
		var sun := root.get_node_or_null("Sun") as DirectionalLight3D
		if sun != null:
			sun.light_energy = 0.22
			sun.light_color = Color(0.62, 0.74, 1.0)

		var out := PackedScene.new()
		var err := out.pack(root)
		if err == OK:
			err = ResourceSaver.save(out, path)
		print("[env] %s -> %s" % [path, err])
		root.free()
	quit(0)
