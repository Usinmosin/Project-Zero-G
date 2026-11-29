extends Node

# 最小数据 Mod 加载器（P1）：
# - 扫描 res://mods/<pack>/mod.json 与 user://mods/<pack>/mod.json
# - mod.json: { id, name, version, icon?, data? }
# - 只负责发现包与资源；内容注册由 ContentRegistry 按命名空间完成。
# - user:// 里的 PNG 不会被 Godot 导入，这里用 Image.load_from_file 生成 ImageTexture。

const MOD_ROOTS := ["res://mods/", "user://mods/"]
const MANIFEST := "mod.json"

var mods: Array[Dictionary] = []
var _icons: Dictionary = {}   # mod_id -> Texture2D


func _ready() -> void:
	scan()


func scan() -> void:
	mods.clear()
	_icons.clear()
	for root in MOD_ROOTS:
		_scan_root(root)
	if mods.is_empty():
		print("[ModLoader] 未发现 Mod")
	else:
		var names: Array[String] = []
		for mod in mods:
			names.append("%s(%s)" % [str(mod["id"]), "user" if str(mod["root"]).begins_with("user://") else "res"])
		print("[ModLoader] 已加载 %d 个 Mod：%s" % [mods.size(), ", ".join(names)])


func _scan_root(root: String) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		var pack_root := root + sub + "/"
		var manifest_path := pack_root + MANIFEST
		if not FileAccess.file_exists(manifest_path):
			continue
		var data = _read_json(manifest_path)
		if typeof(data) != TYPE_DICTIONARY:
			push_warning("ModLoader: mod.json 解析失败 " + manifest_path)
			continue
		if bool(data.get("enabled", true)) == false:
			continue
		var mod_id := str(data.get("id", sub))
		if mod_id == "":
			push_warning("ModLoader: 缺少 id " + manifest_path)
			continue
		for existing in mods:
			if str(existing["id"]) == mod_id:
				push_warning("ModLoader: Mod id 重复，跳过 " + mod_id)
				continue
		mods.append({
			"id": mod_id,
			"name": str(data.get("name", mod_id)),
			"version": str(data.get("version", "")),
			"root": pack_root,
			"manifest": data,
		})


func get_mod(mod_id: String) -> Dictionary:
	for mod in mods:
		if str(mod["id"]) == mod_id:
			return mod
	return {}


func get_icon(mod_id: String) -> Texture2D:
	if _icons.has(mod_id):
		return _icons.get(mod_id)
	var mod := get_mod(mod_id)
	if mod.is_empty():
		return null
	var manifest: Dictionary = mod.get("manifest", {})
	var icon_rel := str(manifest.get("icon", ""))
	if icon_rel == "":
		return null
	var path := str(mod["root"]) + icon_rel
	var tex: Texture2D = null
	if path.begins_with("res://"):
		tex = load(path) as Texture2D
	else:
		var absolute := ProjectSettings.globalize_path(path)
		var image := Image.load_from_file(absolute)
		if image != null:
			tex = ImageTexture.create_from_image(image)
	if tex != null:
		_icons[mod_id] = tex
	return tex


func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed
