extends SceneTree

# 生成全地图共用的环境资源：data/environment/raid_env.tres
# 风格：Quake 3 式低环境光 + 高对比 + 强点光池 + 发光体泛光。
# 运行（headless 即可）：
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/make_raid_env.gd

const OUT_PATH := "res://data/environment/raid_env.tres"


func _initialize() -> void:
	var env := Environment.new()

	# 天空：全项目共用火星天空盒
	env.background_mode = Environment.BG_SKY
	var sky := load("res://data/sky/space_sky.tres") as Sky
	if sky != null:
		env.sky = sky
	env.background_energy_multiplier = 1.0

	# 环境光：压到很低，靠灯具出光池（Q3 的关键）
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.33, 0.44)
	env.ambient_light_energy = 0.16
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# 色调映射：ACES + 稍高对比，避免灰蒙蒙
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	# 泛光：让灯带/火星/枪口火光有辉光
	env.glow_enabled = true
	env.glow_intensity = 1.10
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.85
	env.glow_hdr_scale = 2.0

	# 深色雾：远处压暗，强化出光池
	env.fog_enabled = true
	env.fog_light_color = Color(0.025, 0.03, 0.045)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0

	# 轻微调色：对比、饱和各拉一点
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.16
	env.adjustment_saturation = 1.15

	var dir := DirAccess.open("res://data")
	if dir != null and not DirAccess.dir_exists_absolute("res://data/environment"):
		DirAccess.make_dir_recursive_absolute("res://data/environment")

	var err := ResourceSaver.save(env, OUT_PATH)
	print("[env] saved %s -> %s" % [OUT_PATH, err])
	print("[env] ambient=%.2f fog=%.4f tonemap=%d glow=%s" % [
		env.ambient_light_energy, env.fog_density, env.tonemap_mode, str(env.glow_enabled)])
	quit(0 if err == OK else 1)
