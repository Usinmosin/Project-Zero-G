extends Node

# 最小数据 Mod 加载器（P1）：
# - 扫描 res://mods/<pack>/mod.json 与 user://mods/<pack>/mod.json
# - mod.json: { id, name, version, icon?, data? }
# - 只负责发现包与资源；内容注册由 ContentRegistry 按命名空间完成。
# - user:// 里的 PNG 不会被 Godot 导入，这里用 Image.load_from_file 生成 ImageTexture。

const MOD_ROOTS := ["res://mods/", "user://mods/"]
const MANIFEST := "mod.json"
const CONFIG_PATH := "user://mods_config.json"

var mods: Array[Dictionary] = []        # 启用中的包（按加载顺序）
var discovered: Array[Dictionary] = []  # 全部发现到的包（含禁用）
var _config: Dictionary = {"order": [], "disabled": []}
var _script_state: Dictionary = {}   # mod_id -> {status, error}
var _script_instances: Dictionary = {}
var _icons: Dictionary = {}   # mod_id -> Texture2D


func _ready() -> void:
	scan()


func scan() -> void:
	_config = _load_config()
	mods.clear()
	discovered.clear()
	_icons.clear()
	_script_state.clear()
	_script_instances.clear()
	for root in MOD_ROOTS:
		_scan_root(root)
	# 按配置顺序排序，再按名字；禁用项过滤到 mods 之外
	var order: Array = _config.get("order", [])
	var disabled: Array = _config.get("disabled", [])
	discovered.sort_custom(func(a, b):
		var ia := order.find(str(a["id"]))
		var ib := order.find(str(b["id"]))
		if ia < 0: ia = 9999
		if ib < 0: ib = 9999
		if ia == ib:
			return str(a["name"]) < str(b["name"])
		return ia < ib)
	mods.clear()
	for mod in discovered:
		if disabled.has(str(mod["id"])):
			continue
		mods.append(mod)
	if mods.is_empty():
		print("[ModLoader] 未发现启用的 Mod（发现 %d 个）" % discovered.size())
	else:
		var names: Array[String] = []
		for mod in mods:
			names.append("%s(%s)" % [str(mod["id"]), "user" if str(mod["root"]).begins_with("user://") else "res"])
		print("[ModLoader] 已加载 %d 个 Mod：%s" % [mods.size(), ", ".join(names)])


# ==================== Mod 脚本（受信任，无沙箱）====================
# 在 ContentRegistry 扫描完所有 Mod 数据后调用；脚本可以注册额外内容或改数据。
func run_scripts() -> void:
	_script_state.clear()
	_script_instances.clear()
	for mod in mods:
		var manifest: Dictionary = mod.get("manifest", {})
		var script_rel := str(manifest.get("script", ""))
		if script_rel == "":
			continue
		_run_script(mod, script_rel)


func _run_script(mod: Dictionary, script_rel: String) -> void:
	var mod_id := str(mod.get("id", ""))
	var path := str(mod.get("root", "")) + script_rel
	var script = load(path)
	if script == null or not (script is GDScript) or not script.can_instantiate():
		_script_state[mod_id] = {"status": "failed", "error": "脚本加载失败：" + path}
		push_warning("ModLoader: %s 脚本加载失败 %s" % [mod_id, path])
		return
	var instance = script.new()
	if instance == null or not (instance is ModScript):
		_script_state[mod_id] = {"status": "failed", "error": "脚本必须 extends ModScript"}
		push_warning("ModLoader: %s 的 mod.gd 必须 extends ModScript" % mod_id)
		return
	var ctx := ModContext.new(mod_id, str(mod.get("root", "")), mod.get("manifest", {}))
	_script_state[mod_id] = {"status": "ok", "error": ""}
	_script_instances[mod_id] = instance
	if instance.has_method("on_setup"):
		# 单个脚本的运行时错误只会中断它自己的这次调用；循环继续，其它 Mod 不受影响。
		instance.call("on_setup", ctx)
	print("[ModLoader] Mod 脚本已执行：%s（%s）" % [mod_id, script_rel])


func script_status(mod_id: String) -> String:
	return str(_script_state.get(mod_id, {}).get("status", "none"))


func script_error(mod_id: String) -> String:
	return str(_script_state.get(mod_id, {}).get("error", ""))

func set_enabled(mod_id: String, enabled: bool) -> void:
	var disabled: Array = _config.get("disabled", [])
	disabled.erase(mod_id)
	if not enabled:
		disabled.append(mod_id)
	_config["disabled"] = disabled
	_save_config()
	scan()


func is_enabled(mod_id: String) -> bool:
	for mod in mods:
		if str(mod["id"]) == mod_id:
			return true
	return false


func move(mod_id: String, delta: int) -> void:
	var ids: Array = []
	for mod in discovered:
		ids.append(str(mod["id"]))
	var index := ids.find(mod_id)
	if index < 0:
		return
	var target := clampi(index + delta, 0, ids.size() - 1)
	if target == index:
		return
	ids.remove_at(index)
	ids.insert(target, mod_id)
	_config["order"] = ids
	_save_config()
	scan()


func open_mods_folder() -> void:
	var dir := OS.get_user_data_dir() + "/mods"
	DirAccess.make_dir_recursive_absolute(dir)
	OS.shell_open(dir)


func _load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {"order": [], "disabled": []}
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return {"order": [], "disabled": []}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"order": [], "disabled": []}
	var out := {"order": [], "disabled": []}
	var order = parsed.get("order", [])
	var disabled = parsed.get("disabled", [])
	if order is Array:
		for id in order:
			out["order"].append(str(id))
	if disabled is Array:
		for id in disabled:
			out["disabled"].append(str(id))
	return out


func _save_config() -> void:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(_config, "  "))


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
		var duplicate := false
		for existing in discovered:
			if str(existing["id"]) == mod_id:
				duplicate = true
				break
		if duplicate:
			push_warning("ModLoader: Mod id 重复，跳过 " + mod_id)
			continue
		discovered.append({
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
