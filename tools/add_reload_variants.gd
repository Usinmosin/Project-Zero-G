extends SceneTree

# 给 data/weapons/frames/ 下的武器 SpriteFrames 补全换弹动画变体。
# 这是编辑器/命令行工具，不在运行时改共享资源（运行时会回退到 reload）。
# 用法：
#   Godot --headless --path <项目目录> --script res://tools/add_reload_variants.gd

const FRAME_DIR := "res://data/weapons/frames/"
const VARIANTS: Array[String] = ["reload_empty", "reload_tactical", "reload_stage_1", "reload_stage_2"]


func _initialize() -> void:
	var dir := DirAccess.open(FRAME_DIR)
	if dir == null:
		print("目录不存在 ", FRAME_DIR)
		quit(1)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	var changed := 0
	while fname != "":
		if fname.ends_with(".tres"):
			if _ensure(FRAME_DIR + fname):
				changed += 1
		fname = dir.get_next()
	dir.list_dir_end()
	print("已更新 %d 个 SpriteFrames" % changed)
	quit(0)


func _ensure(path: String) -> bool:
	var frames := load(path) as SpriteFrames
	if frames == null or not frames.has_animation(&"reload"):
		return false
	var uid := _read_uid(path)
	var did_change := false
	for v in VARIANTS:
		var anim := StringName(v)
		if frames.has_animation(anim):
			continue
		frames.add_animation(anim)
		frames.set_animation_speed(anim, frames.get_animation_speed(&"reload"))
		frames.set_animation_loop(anim, false)
		for i in range(frames.get_frame_count(&"reload")):
			frames.add_frame(
				anim,
				frames.get_frame_texture(&"reload", i),
				frames.get_frame_duration(&"reload", i)
			)
		did_change = true
	if did_change:
		ResourceSaver.save(frames, path)
		_restore_uid(path, uid)
	return did_change


func _read_uid(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var first := f.get_line()
	f.close()
	var idx := first.find("uid=\"")
	if idx >= 0:
		return first.substr(idx + 5).get_slice("\"", 0)
	return ""


# ResourceSaver 在 headless 下可能丢掉 .tres 头部的 uid，这里补回去，避免 ext_resource 失配
func _restore_uid(path: String, uid: String) -> void:
	if uid == "":
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()

	var re := RegEx.new()
	re.compile('(\\[gd_resource type="SpriteFrames" format=3)(\\])')
	text = re.sub(text, '$1 uid="' + uid + '"$2', true)

	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(text)
	out.close()
