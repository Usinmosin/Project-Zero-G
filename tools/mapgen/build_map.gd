extends SceneTree

# 生活区（栖木环）白模生成器。
# 读取 tools/mapgen/life_1.json，生成 scenes/maps/life_1.tscn。
# 运行：
#   "F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script tools/mapgen/build_map.gd
#
# 生成的是普通 StaticBody3D + BoxMesh 节点，方便在编辑器里按 Zone 替换材质。
# 只负责结构与玩法占位；最终材质、家具细节、雾/音效由美术后续添加。

const DEFAULT_SPEC := "res://tools/mapgen/life_1.json"
const DEFAULT_OUT := "res://scenes/maps/life_1.tscn"
const MAT_DIR := "res://data/materials/wb/"

const FLOOR_MATS := {
	"dock": "wb_floor_dock",
	"warm": "wb_floor_warm",
	"clinic": "wb_floor_clinic",
	"green": "wb_floor_green",
	"hazard": "wb_floor_hazard",
	"extract": "wb_floor_extract",
	"industrial": "wb_floor_dock",
	"cold": "wb_floor_clinic",
}

const POOL_BASIC := "res://data/loot/pools/pool_basic_supplies.tres"
const POOL_MEDICAL := "res://data/loot/pools/pool_medical_supplies.tres"
const POOL_HIGH := "res://data/loot/pools/pool_depot_highvalue.tres"

var spec_path := DEFAULT_SPEC
var out_scene := DEFAULT_OUT
var spec: Dictionary
var scene_root: Node3D
var map: Node3D
var ceils: Node3D
var _mats: Dictionary = {}
var _wall_count := 0
var _node_count := 0
var _pending: Array = []
var _session_pending: Dictionary = {}
var _theme: Dictionary = {}
var _surface_cache: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--spec="):
			spec_path = a.trim_prefix("--spec=")
		elif a.begins_with("--out="):
			out_scene = a.trim_prefix("--out=")
	var text := FileAccess.get_file_as_string(spec_path)
	if text.is_empty():
		push_error("读不到规格文件: " + spec_path)
		quit(1)
		return
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("规格文件不是 JSON 对象: " + spec_path)
		quit(1)
		return
	spec = parsed

	# SceneTree 的 root 在 _initialize 阶段还没进树，等一帧再建
	call_deferred("_run")


func _run() -> void:
	scene_root = Node3D.new()
	scene_root.name = str(spec.get("root_name", "LifeMap"))
	# 必须在树里：owner 只有在 owner 是树内祖先时才有效，PackedScene 才会保存子节点
	get_root().add_child(scene_root)
	print("[build] scene_root inside=", scene_root.is_inside_tree(), " root inside=", get_root().is_inside_tree())

	_load_materials()
	_theme = spec.get("theme", {})
	_build_environment()
	_build_world()
	_bake_navigation()
	_build_ceilings(ceils)
	_build_gameplay()

	# 离开树后再恢复脚本/属性，避免 _ready 在生成阶段跑起来
	get_root().remove_child(scene_root)
	_restore_pending()
	_save_scene()

	print("[build] 完成：墙体 %d 段，节点 %d 个" % [_wall_count, _node_count])
	quit(0)


# ============================================================ 基础

func _load_materials() -> void:
	for key in ["wb_wall", "wb_ceiling", "wb_cover", "wb_trim", "wb_extract", "wb_hazard", "wb_glass", "wb_container", "wb_cold"]:
		_mats[key] = load(MAT_DIR + key + ".tres")
	for key in FLOOR_MATS.values():
		_mats[key] = load(MAT_DIR + key + ".tres")


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	push_warning("缺少材质: " + key)
	return null


func _surface(key: String, fallback := "wb_wall") -> Material:
	if key == "":
		return _mat(fallback)
	if not _surface_cache.has(key):
		_surface_cache[key] = load("res://data/materials/surfaces/%s.tres" % key)
	var m = _surface_cache[key]
	if m == null:
		push_warning("缺少表面材质: " + key)
		return _mat(fallback)
	return m


func _san(s: String) -> String:
	return s.replace("/", "_").replace(":", "_").replace(".", "_").replace("@", "_").replace("\"", "")


func _num(v: float) -> String:
	var s := "%.2f" % v
	return s.replace("-", "m").replace(".", "p")


func _container(name: String, parent: Node) -> Node3D:
	var n := Node3D.new()
	n.name = name
	parent.add_child(n)
	n.owner = scene_root
	_node_count += 1
	return n


func _box(name: String, parent: Node, pos: Vector3, size: Vector3, mat: Material,
		collision := true, rot_y := 0.0, layer := 4) -> Node3D:
	if collision:
		var body := StaticBody3D.new()
		body.name = name
		body.position = pos
		body.rotation_degrees.y = rot_y
		body.collision_layer = layer
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		var mi := MeshInstance3D.new()
		mi.name = "MeshInstance3D"
		var mesh := BoxMesh.new()
		mesh.size = size
		mi.mesh = mesh
		mi.material_override = mat
		body.add_child(mi)
		# 先入树，再设 owner；否则 owner 不是树内祖先，会被拒绝
		parent.add_child(body)
		body.owner = scene_root
		col.owner = scene_root
		mi.owner = scene_root
		_node_count += 1
		return body
	var mi2 := MeshInstance3D.new()
	mi2.name = name
	mi2.position = pos
	mi2.rotation_degrees.y = rot_y
	var mesh2 := BoxMesh.new()
	mesh2.size = size
	mi2.mesh = mesh2
	mi2.material_override = mat
	parent.add_child(mi2)
	mi2.owner = scene_root
	_node_count += 1
	return mi2


func _primitive(name: String, parent: Node, pos: Vector3, size: Vector3, mat: Material,
		collision: bool, rot_y: float, shape_type: String, layer := 4) -> Node3D:
	var node: Node3D
	var mesh: Mesh
	if shape_type == "cylinder":
		var cm := CylinderMesh.new()
		cm.top_radius = maxf(size.x * 0.5, 0.01)
		cm.bottom_radius = maxf(size.x * 0.5, 0.01)
		cm.height = maxf(size.y, 0.01)
		cm.radial_segments = 10
		mesh = cm
	elif shape_type == "sphere":
		var sm := SphereMesh.new()
		sm.radius = maxf(minf(size.x, size.z) * 0.5, 0.01)
		sm.height = maxf(size.y, 0.01)
		sm.radial_segments = 10
		sm.rings = 5
		mesh = sm
	else:
		return _box(name, parent, pos, size, mat, collision, rot_y, layer)
	if collision:
		var body := StaticBody3D.new()
		body.name = name
		body.position = pos
		body.rotation_degrees.y = rot_y
		body.collision_layer = layer
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		if shape_type == "cylinder":
			var cs := CylinderShape3D.new()
			cs.radius = maxf(size.x * 0.5, 0.01)
			cs.height = maxf(size.y, 0.01)
			col.shape = cs
		else:
			var ss := SphereShape3D.new()
			ss.radius = maxf(minf(size.x, size.z) * 0.5, 0.01)
			col.shape = ss
		body.add_child(col)
		var mi := MeshInstance3D.new()
		mi.name = "MeshInstance3D"
		mi.mesh = mesh
		mi.material_override = mat
		body.add_child(mi)
		parent.add_child(body)
		body.owner = scene_root
		col.owner = scene_root
		mi.owner = scene_root
		_node_count += 1
		return body
	var mi2 := MeshInstance3D.new()
	mi2.name = name
	mi2.position = pos
	mi2.rotation_degrees.y = rot_y
	mi2.mesh = mesh
	mi2.material_override = mat
	parent.add_child(mi2)
	mi2.owner = scene_root
	_node_count += 1
	return mi2


func _add_instance(name: String, parent: Node, scene_path: String, pos: Vector3,
		rot_y := 0.0, props := {}) -> Node:
	var ps := load(scene_path) as PackedScene
	if ps == null:
		push_error("加载失败: " + scene_path)
		return null
	var n := ps.instantiate()
	n.name = name
	if n is Node3D:
		n.position = pos
		n.rotation_degrees.y = rot_y
	# 生成阶段不让脚本 _ready 跑：先摘脚本，入树设 owner，出树后再恢复
	var rec := {"node": n, "scripts": [], "props": props}
	_strip_scripts(n, rec)
	parent.add_child(n)
	n.owner = scene_root
	_pending.append(rec)
	_node_count += 1
	return n


func _strip_scripts(n: Node, rec: Dictionary) -> void:
	var s = n.get_script()
	if s != null:
		rec.scripts.append([n, s])
		n.set_script(null)
	for c in n.get_children():
		_strip_scripts(c, rec)


func _restore_pending() -> void:
	for rec in _pending:
		for pair in rec.scripts:
			var node: Node = pair[0]
			node.set_script(pair[1])
		for key in rec.props.keys():
			rec.node.set(key, rec.props[key])
	_pending.clear()
	if not _session_pending.is_empty():
		var session: Node = _session_pending.node
		session.set_script(_session_pending.script)
		session.set("raid_duration", _session_pending.duration)
		_session_pending.clear()


# ============================================================ 环境

func _build_environment() -> void:
	# 全地图共用 data/environment/raid_env.tres（低环境光 + 高对比 + 泛光 + 深雾）。
	# 指向共享资源而不是每图内嵌副本：改一处即可全图生效；资源缺失时才退回内嵌默认值。
	var env := load("res://data/environment/raid_env.tres") as Environment
	if env == null:
		env = Environment.new()
		env.background_mode = Environment.BG_SKY
		var sky := load("res://data/sky/space_sky.tres") as Sky
		if sky != null:
			env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.28, 0.33, 0.44)
		env.ambient_light_energy = 0.18
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.glow_enabled = true
		env.fog_enabled = true
		env.fog_light_color = Color(0.025, 0.03, 0.045)
		env.fog_light_energy = 0.55
		env.fog_density = 0.0028
		env.fog_sky_affect = 0.0
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.12

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	scene_root.add_child(we)
	we.owner = scene_root
	_node_count += 1

	# 太阳只做冷色轮廓光，不参与照明主体，避免冲淡灯具形成的光池
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.22
	sun.light_color = Color(0.62, 0.74, 1.0)
	sun.shadow_enabled = false
	scene_root.add_child(sun)
	sun.owner = scene_root
	_node_count += 1

func _build_world() -> void:
	map = Node3D.new()
	map.name = "Map"
	scene_root.add_child(map)
	map.owner = scene_root

	var arch := _container("Architecture", map)
	var floors := _container("Floors", arch)
	var walls := _container("Walls", arch)
	var trim := _container("Trim", arch)
	ceils = _container("Ceilings", arch)
	var props := _container("Props", map)
	var mezz := _container("Mezzanines", map)
	var signs := _container("Signs", map)
	var lights := _container("Lights", map)

	_build_floors(floors)
	_build_walls(walls, trim)
	_build_mezzanines(mezz)
	_build_props(props)
	_build_bulkheads(props, signs)
	_build_signs(signs)
	_build_lights(lights)


func _build_floors(parent: Node3D) -> void:
	for r in spec["rooms"]:
		var x1 := float(r["x1"])
		var x2 := float(r["x2"])
		var z1 := float(r["z1"])
		var z2 := float(r["z2"])
		var zone_key := str(r["floor"])
		var room_key := str(r["name"])
		var surface_key := ""
		if _theme.has("floor_by_room") and _theme["floor_by_room"].has(room_key):
			surface_key = str(_theme["floor_by_room"][room_key])
		if surface_key == "" and _theme.has("floor_by_zone"):
			surface_key = str(_theme["floor_by_zone"].get(zone_key, ""))
		if surface_key == "":
			surface_key = str(_theme.get("floor", ""))
		var floor_mat: Material = _surface(surface_key, FLOOR_MATS.get(zone_key, "wb_floor_dock")) if surface_key != "" else _mat(FLOOR_MATS.get(zone_key, "wb_floor_dock"))
		_box("Floor_" + _san(str(r["name"])), parent,
			Vector3((x1 + x2) * 0.5, -0.1, (z1 + z2) * 0.5),
			Vector3(x2 - x1, 0.2, z2 - z1), floor_mat, true)

	# 门洞/开口下的过门石：把两块独立地板缝补起来，避免导航在墙缝处断开
	var i := 0
	for o in spec["openings"]:
		var axis := str(o["axis"])
		var fixed := float(o["fixed"])
		var a := float(o["start"])
		var b := float(o["end"])
		var w := b - a + 0.6
		var d := 0.9
		var pos := Vector3((a + b) * 0.5, -0.09, fixed) if axis == "z" else Vector3(fixed, -0.09, (a + b) * 0.5)
		var size := Vector3(w, 0.2, d) if axis == "z" else Vector3(d, 0.2, w)
		_box("Threshold_%02d" % i, parent, pos, size, _surface(str(_theme.get("threshold", "")), "wb_trim"), true)
		i += 1


func _segments() -> Array:
	var segs: Array = []
	for r in spec["rooms"]:
		var x1 := float(r["x1"])
		var x2 := float(r["x2"])
		var z1 := float(r["z1"])
		var z2 := float(r["z2"])
		var h := float(r["height"])
		segs.append({"axis": "z", "fixed": z1, "start": x1, "end": x2, "height": h})
		segs.append({"axis": "z", "fixed": z2, "start": x1, "end": x2, "height": h})
		segs.append({"axis": "x", "fixed": x1, "start": z1, "end": z2, "height": h})
		segs.append({"axis": "x", "fixed": x2, "start": z1, "end": z2, "height": h})
	return segs


func _opening_at(axis: String, fixed: float, mid: float) -> Dictionary:
	for o in spec["openings"]:
		if str(o["axis"]) != axis:
			continue
		if abs(float(o["fixed"]) - fixed) > 0.01:
			continue
		if mid > float(o["start"]) + 0.001 and mid < float(o["end"]) - 0.001:
			return o
	return {}


func _wall_height_for(axis: String, fixed: float, a: float, b: float) -> float:
	var h := 0.0
	var mid := (a + b) * 0.5
	for s in _segments():
		if s.axis != axis or abs(s.fixed - fixed) > 0.01:
			continue
		if mid > s.start - 0.001 and mid < s.end + 0.001:
			h = maxf(h, s.height)
	return h if h > 0.0 else 4.0


func _build_walls(parent: Node3D, trim_parent: Node3D) -> void:
	var thickness := 0.3
	var wall_mat: Material = _surface(str(_theme.get("wall", "")), "wb_wall")
	var trim_mat: Material = _surface(str(_theme.get("trim", "")), "wb_trim")
	var lintel_mat: Material = _surface(str(_theme.get("lintel", "")), "wb_wall") if str(_theme.get("lintel", "")) != "" else wall_mat
	var segs := _segments()
	var lines: Dictionary = {}
	for s in segs:
		var key := "%s|%.2f" % [s.axis, s.fixed]
		if not lines.has(key):
			lines[key] = {"axis": s.axis, "fixed": s.fixed, "segs": [], "breaks": []}
		var line: Dictionary = lines[key]
		line.segs.append(s)
		line.breaks.append(s.start)
		line.breaks.append(s.end)

	for o in spec["openings"]:
		var key := "%s|%.2f" % [o.axis, float(o.fixed)]
		if lines.has(key):
			var line2: Dictionary = lines[key]
			line2.breaks.append(float(o.start))
			line2.breaks.append(float(o.end))

	for key in lines.keys():
		var line3: Dictionary = lines[key]
		var breaks: Array = line3.breaks.duplicate()
		breaks.sort()
		var uniq: Array = []
		for b in breaks:
			if uniq.is_empty() or abs(float(b) - float(uniq[uniq.size() - 1])) > 0.001:
				uniq.append(float(b))
		for i in range(uniq.size() - 1):
			var a := float(uniq[i])
			var b := float(uniq[i + 1])
			if b - a < 0.01:
				continue
			var mid := (a + b) * 0.5
			var h := 0.0
			for s in line3.segs:
				if mid > float(s.start) - 0.001 and mid < float(s.end) + 0.001:
					h = maxf(h, float(s.height))
			if h <= 0.0:
				continue
			if not _opening_at(str(line3.axis), float(line3.fixed), mid).is_empty():
				continue
			var name := "W_%s_%s_%s_%s" % [line3.axis, _num(float(line3.fixed)), _num(a), _num(b)]
			if str(line3.axis) == "z":
				_box(name, parent, Vector3(mid, h * 0.5, float(line3.fixed)),
					Vector3(b - a, h, thickness), wall_mat, true)
			else:
				_box(name, parent, Vector3(float(line3.fixed), h * 0.5, mid),
					Vector3(thickness, h, b - a), wall_mat, true)
			_wall_count += 1

	# 门洞上方的过梁 + 门框
	for o in spec["openings"]:
		var axis := str(o["axis"])
		var fixed := float(o["fixed"])
		var a := float(o["start"])
		var b := float(o["end"])
		var oh := float(o.get("height", 2.4))
		var h := _wall_height_for(axis, fixed, a, b)
		if h > oh + 0.01:
			var lname := "Lintel_%s_%s_%s" % [axis, _num(fixed), _num(a)]
			if axis == "z":
				_box(lname, parent, Vector3((a + b) * 0.5, (oh + h) * 0.5, fixed),
					Vector3(b - a, h - oh, thickness), lintel_mat, true)
			else:
				_box(lname, parent, Vector3(fixed, (oh + h) * 0.5, (a + b) * 0.5),
					Vector3(thickness, h - oh, b - a), lintel_mat, true)
			_wall_count += 1
		# 门框（装饰，不碰撞）
		var t := thickness + 0.12
		var trim_w := 0.14
		if axis == "z":
			_box("TrimL_" + _num(a), trim_parent, Vector3(a + trim_w * 0.5, oh * 0.5, fixed),
				Vector3(trim_w, oh, t), trim_mat, false)
			_box("TrimR_" + _num(b), trim_parent, Vector3(b - trim_w * 0.5, oh * 0.5, fixed),
				Vector3(trim_w, oh, t), trim_mat, false)
			_box("TrimT_" + _num(a), trim_parent, Vector3((a + b) * 0.5, oh - trim_w * 0.5, fixed),
				Vector3(b - a, trim_w, t), trim_mat, false)
		else:
			_box("TrimL_" + _num(a), trim_parent, Vector3(fixed, oh * 0.5, a + trim_w * 0.5),
				Vector3(t, oh, trim_w), trim_mat, false)
			_box("TrimR_" + _num(b), trim_parent, Vector3(fixed, oh * 0.5, b - trim_w * 0.5),
				Vector3(t, oh, trim_w), trim_mat, false)
			_box("TrimT_" + _num(a), trim_parent, Vector3(fixed, oh - trim_w * 0.5, (a + b) * 0.5),
				Vector3(t, trim_w, b - a), trim_mat, false)


func _build_ceilings(parent: Node3D) -> void:
	var t := 0.12
	var ceil_mat: Material = _surface(str(_theme.get("ceiling", "")), "wb_ceiling")
	var trim_mat: Material = _surface(str(_theme.get("trim", "")), "wb_trim")
	for r in spec["rooms"]:
		var x1 := float(r["x1"])
		var x2 := float(r["x2"])
		var z1 := float(r["z1"])
		var z2 := float(r["z2"])
		var h := float(r["height"])
		var name := "Ceil_" + _san(str(r["name"]))
		if r.has("skylight"):
			var sk: Array = r["skylight"]
			var sx1 := float(sk[0])
			var sx2 := float(sk[1])
			var sz1 := float(sk[2])
			var sz2 := float(sk[3])
			var pieces := [
				[x1, sx1, z1, z2],
				[sx2, x2, z1, z2],
				[sx1, sx2, z1, sz1],
				[sx1, sx2, sz2, z2],
			]
			var i := 0
			for p in pieces:
				if float(p[1]) - float(p[0]) < 0.01 or float(p[3]) - float(p[2]) < 0.01:
					continue
				_box("%s_%d" % [name, i], parent,
					Vector3((float(p[0]) + float(p[1])) * 0.5, h, (float(p[2]) + float(p[3])) * 0.5),
					Vector3(float(p[1]) - float(p[0]), t, float(p[3]) - float(p[2])),
					ceil_mat, false)
				i += 1
			# 天窗压边
			for p in [
				[sx1 - 0.12, sx1, sz1 - 0.12, sz2 + 0.12],
				[sx2, sx2 + 0.12, sz1 - 0.12, sz2 + 0.12],
				[sx1, sx2, sz1 - 0.12, sz1],
				[sx1, sx2, sz2, sz2 + 0.12],
			]:
				var cx := (float(p[0]) + float(p[1])) * 0.5
				var cz := (float(p[2]) + float(p[3])) * 0.5
				var w := maxf(float(p[1]) - float(p[0]), 0.12)
				var d := maxf(float(p[3]) - float(p[2]), 0.12)
				_box("SkyTrim_%s_%d" % [name, i], parent, Vector3(cx, h - 0.08, cz),
					Vector3(w, 0.16, d), trim_mat, false)
				i += 1
		else:
			_box(name, parent, Vector3((x1 + x2) * 0.5, h, (z1 + z2) * 0.5),
				Vector3(x2 - x1, t, z2 - z1), ceil_mat, false)


func _build_mezzanines(parent: Node3D) -> void:
	for m in spec["mezzanines"]:
		var x1 := float(m["x1"])
		var x2 := float(m["x2"])
		var z1 := float(m["z1"])
		var z2 := float(m["z2"])
		var y := float(m["y"])
		var th := float(m.get("thickness", 0.2))
		var group := _container("Mezz_" + _san(str(m["id"])), parent)
		var walk_mat: Material = _surface(str(_theme.get("catwalk", "")), "wb_cover")
		var rail_mat: Material = _surface(str(_theme.get("trim", "")), "wb_trim")
		_box("Platform_" + _san(str(m["id"])), group,
			Vector3((x1 + x2) * 0.5, y - th * 0.5, (z1 + z2) * 0.5),
			Vector3(x2 - x1, th, z2 - z1), walk_mat, true)

		# 支持多个坡道
		var stairs: Array = []
		if m.has("stairs"):
			stairs = m["stairs"]
		elif m.has("stair"):
			stairs = [m["stair"]]
		var gaps: Array = []
		for st in stairs:
			var sx1 := float(st["x1"])
			var sx2 := float(st["x2"])
			var sz1 := float(st["z1"])
			var sz2 := float(st["z2"])
			gaps.append([sx1, sx2])
			var run := sz2 - sz1
			var rise := y
			var length := sqrt(run * run + rise * rise)
			var angle := rad_to_deg(atan2(rise, run))
			var ramp := StaticBody3D.new()
			ramp.name = "Ramp_" + _san(str(m["id"])) + "_%d" % gaps.size()
			ramp.position = Vector3((sx1 + sx2) * 0.5, rise * 0.5, (sz1 + sz2) * 0.5)
			ramp.rotation_degrees = Vector3(angle, 0, 0)
			ramp.collision_layer = 4
			ramp.collision_mask = 0
			var rshape := BoxShape3D.new()
			rshape.size = Vector3(sx2 - sx1, 0.15, length)
			var rcol := CollisionShape3D.new()
			rcol.name = "CollisionShape3D"
			rcol.shape = rshape
			ramp.add_child(rcol)
			var rmesh := BoxMesh.new()
			rmesh.size = rshape.size
			var rmi := MeshInstance3D.new()
			rmi.name = "MeshInstance3D"
			rmi.mesh = rmesh
			rmi.material_override = _mat("wb_cover")
			ramp.add_child(rmi)
			group.add_child(ramp)
			ramp.owner = scene_root
			rcol.owner = scene_root
			rmi.owner = scene_root
			_node_count += 1
			_box("StairRailL_%d" % gaps.size(), group, Vector3(sx1 - 0.05, y * 0.5, (sz1 + sz2) * 0.5),
				Vector3(0.1, y, run), rail_mat, true)
			_box("StairRailR_%d" % gaps.size(), group, Vector3(sx2 + 0.05, y * 0.5, (sz1 + sz2) * 0.5),
				Vector3(0.1, y, run), rail_mat, true)

		# 平台栏杆：南边留坡道口，西/东封边
		var rail_h := 1.0
		var rt := 0.08
		var rail_y := y + rail_h * 0.5
		gaps.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var cursor := x1
		var gi := 0
		for g in gaps:
			var gx1 := float(g[0])
			var gx2 := float(g[1])
			if gx1 - cursor > 0.1:
				_box("RailS_%d" % gi, group, Vector3((cursor + gx1) * 0.5, rail_y, z2),
					Vector3(gx1 - cursor, rail_h, rt), rail_mat, true)
				gi += 1
			cursor = maxf(cursor, gx2)
		if x2 - cursor > 0.1:
			_box("RailS_%d" % gi, group, Vector3((cursor + x2) * 0.5, rail_y, z2),
				Vector3(x2 - cursor, rail_h, rt), rail_mat, true)
		_box("RailW", group, Vector3(x1, rail_y, (z1 + z2) * 0.5),
			Vector3(rt, rail_h, z2 - z1), rail_mat, true)
		_box("RailE", group, Vector3(x2, rail_y, (z1 + z2) * 0.5),
			Vector3(rt, rail_h, z2 - z1), rail_mat, true)


func _build_props(parent: Node3D) -> void:
	var i := 0
	for p in spec["props"]:
		var name := "Prop_%s_%02d" % [_san(str(p["name"])), i]
		var pos := Vector3(float(p["x"]), float(p.get("y", 0.0)) + float(p["h"]) * 0.5, float(p["z"]))
		var size := Vector3(float(p["w"]), float(p["h"]), float(p["d"]))
		var mkey := str(p.get("mat", "cover"))
		var prop_mat: Material = null
		if mkey == "container":
			var arr: Array = _theme.get("containers", [])
			if not arr.is_empty():
				prop_mat = _surface(str(arr[i % arr.size()]), "wb_container")
			else:
				prop_mat = _mat("wb_container")
		elif mkey == "wood":
			prop_mat = _surface(str(_theme.get("wood", "")), "wb_cover")
		elif mkey == "fabric":
			prop_mat = _surface(str(_theme.get("fabric", "")), "wb_cover")
		elif mkey == "metal":
			prop_mat = _surface(str(_theme.get("metal", "")), "wb_cover")
		elif mkey == "hazard":
			prop_mat = _surface(str(_theme.get("hazard", "")), "wb_hazard")
		elif mkey == "cold":
			prop_mat = _surface(str(_theme.get("cold", "")), "wb_cold")
		elif mkey == "glass":
			prop_mat = _surface(str(_theme.get("glass", "")), "wb_glass")
		elif mkey in ["plaza_stone", "soil", "plant_green", "plant_dark", "screen", "plastic_white", "cardboard", "rug_red", "awning_orange", "awning_teal", "cable_black"]:
			prop_mat = _surface(mkey, "wb_cover")
		elif mkey == "cover":
			var nm := str(p.get("name", ""))
			if nm.contains("帘"):
				prop_mat = _surface(str(_theme.get("glass", "")), "wb_glass")
			elif nm.contains("床") or nm.contains("沙发") or nm.contains("长凳"):
				prop_mat = _surface(str(_theme.get("fabric", "")), "wb_cover")
			elif nm.contains("桌") or nm.contains("花池") or nm.contains("水培") or nm.contains("茶几") or nm.contains("电视柜") or nm.contains("公告") or nm.contains("育苗") or nm.contains("长椅"):
				prop_mat = _surface(str(_theme.get("wood", "")), "wb_cover")
			elif nm.contains("货箱") or nm.contains("货柜"):
				var arr2: Array = _theme.get("containers", [])
				if not arr2.is_empty():
					prop_mat = _surface(str(arr2[i % arr2.size()]), "wb_container")
				else:
					prop_mat = _mat("wb_container")
			elif nm.contains("柜") or nm.contains("架") or nm.contains("洗衣机") or nm.contains("水箱") or nm.contains("发电机") or nm.contains("台面") or nm.contains("器械") or nm.contains("保险箱") or nm.contains("转盘") or nm.contains("扫描") or nm.contains("泊位") or nm.contains("叉车") or nm.contains("传送带"):
				prop_mat = _surface(str(_theme.get("metal", "")), "wb_cover")
			else:
				prop_mat = _surface(str(_theme.get("prop_cover", "")), "wb_cover")
		else:
			prop_mat = _surface(str(_theme.get("prop_cover", "")), "wb_cover")
		var shape_type := str(p.get("shape", "box"))
		if shape_type == "box":
			_box(name, parent, pos, size, prop_mat, bool(p.get("collision", true)),
				float(p.get("rot", 0.0)))
		else:
			_primitive(name, parent, pos, size, prop_mat, bool(p.get("collision", true)),
				float(p.get("rot", 0.0)), shape_type)
		i += 1


func _build_bulkheads(props: Node3D, signs: Node3D) -> void:
	for b in spec["bulkheads"]:
		if str(b["axis"]) == "x":
			var x := float(b["fixed"])
			var z1 := float(b["start"])
			var z2 := float(b["end"])
			_box("Bulkhead_" + _san(str(b["name"])), props,
				Vector3(x, 1.5, (z1 + z2) * 0.5), Vector3(0.36, 3.0, z2 - z1),
				_surface(str(_theme.get("hazard", "")), "wb_hazard"), false)
			var lbl := Label3D.new()
			lbl.name = "Sign_Bulkhead"
			lbl.text = str(b["name"]) + "\n需要工程切割器"
			lbl.font_size = 28
			lbl.outline_size = 8
			lbl.modulate = Color("#ff8a78")
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.position = Vector3(x - 0.3, 2.1, (z1 + z2) * 0.5)
			signs.add_child(lbl)
			lbl.owner = scene_root
		else:
			var z := float(b["fixed"])
			var x1 := float(b["start"])
			var x2 := float(b["end"])
			_box("Bulkhead_" + _san(str(b["name"])), props,
				Vector3((x1 + x2) * 0.5, 1.5, z), Vector3(x2 - x1, 3.0, 0.36),
				_surface(str(_theme.get("hazard", "")), "wb_hazard"), false)


func _build_signs(parent: Node3D) -> void:
	for s in spec["signs"]:
		var lbl := Label3D.new()
		lbl.name = "Sign_%02d" % parent.get_child_count()
		lbl.text = str(s["text"])
		lbl.font_size = int(s.get("size", 40))
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0, 0, 0, 0.85)
		lbl.modulate = Color(str(s.get("color", "#ffffff")))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.double_sided = true
		lbl.no_depth_test = false
		lbl.position = Vector3(float(s["x"]), float(s["y"]), float(s["z"]))
		parent.add_child(lbl)
		lbl.owner = scene_root


func _build_lights(parent: Node3D) -> void:
	# Q3 式照明：环境光很低，灯是主要的体积感来源；不做实时阴影（性能），靠衰减出光池。
	var light_scale := float(_theme.get("light_scale", 1.0))
	for l in spec["lights"]:
		var light := OmniLight3D.new()
		light.name = "Light_%02d" % parent.get_child_count()
		light.position = Vector3(float(l["x"]), float(l["y"]), float(l["z"]))
		light.omni_range = float(l.get("range", 10.0))
		light.light_energy = float(l.get("energy", 1.0)) * 3.4 * light_scale
		light.light_color = Color(str(l.get("color", "#ffffff")))
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		light.light_specular = 0.55
		light.light_volumetric_fog_energy = 0.0
		parent.add_child(light)
		light.owner = scene_root


func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.45
	nav_mesh.agent_height = 1.8
	nav_mesh.agent_max_climb = 0.55
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.2
	nav_mesh.region_min_size = 2.0
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN

	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, map)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)

	var polys := nav_mesh.get_polygon_count()
	print("[build] 导航网格多边形: ", polys, "，顶点: ", nav_mesh.get_vertices().size())
	if polys <= 0:
		push_error("导航网格为空：检查地板碰撞与解析设置")

	var region := NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	region.navigation_mesh = nav_mesh
	map.add_child(region)
	region.owner = scene_root
	_node_count += 1


# ============================================================ 玩法

func _build_gameplay() -> void:
	# Projectiles 必须在 Player 之前：WeaponController 在 _ready 里按组找它
	var projectiles := Node3D.new()
	projectiles.name = "Projectiles"
	projectiles.add_to_group("projectiles")
	scene_root.add_child(projectiles)
	projectiles.owner = scene_root
	_node_count += 1

	# Player 必须在 Enemies / RaidSession 之前
	var player := _add_instance("Player", scene_root, "res://scenes/entities/player.tscn",
		Vector3(float(spec["player"]["x"]), float(spec["player"]["y"]), float(spec["player"]["z"])),
		float(spec["player"].get("yaw", 0.0)))

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	enemies.add_to_group("enemy_container")
	scene_root.add_child(enemies)
	enemies.owner = scene_root
	_node_count += 1
	_build_markers(enemies)

	# 固定敌人（炮塔等）：不进 enemy_container，避免 F1 刷新被清掉
	if spec.has("fixed_enemies"):
		var fixed_root := Node3D.new()
		fixed_root.name = "FixedEnemies"
		scene_root.add_child(fixed_root)
		fixed_root.owner = scene_root
		_node_count += 1
		var fi := 0
		for fe in spec["fixed_enemies"]:
			_add_instance("Fixed_%02d_%s" % [fi, _san(str(fe.get("name", "固定敌人")))],
				fixed_root, "res://scenes/entities/enemy.tscn",
				Vector3(float(fe["x"]), 0.0, float(fe["z"])), 0.0,
				{"enemy_data": load(str(fe["enemy"]))})
			fi += 1

	_add_instance("RaidUI", scene_root, "res://scenes/ui/raid_ui.tscn", Vector3.ZERO)

	var session := Node.new()
	session.name = "RaidSession"
	scene_root.add_child(session)
	session.owner = scene_root
	_session_pending = {
		"node": session,
		"script": load("res://scripts/raid/raid_session.gd"),
		"duration": float(spec.get("raid_time_limit", 420.0)),
	}
	_node_count += 1

	var gameplay := _container("Gameplay", scene_root)
	var loot_root := _container("Loot", gameplay)
	var ground_root := _container("GroundSpawns", gameplay)
	var doors := _container("Doors", scene_root)
	var extracts := _container("Extractions", scene_root)

	_build_loot(loot_root, ground_root)
	_build_doors(doors)
	_build_extractions(extracts)


func _marker(parent: Node3D, name: String, pos: Vector3, groups: Array) -> void:
	var m := Marker3D.new()
	m.name = name
	m.position = pos
	parent.add_child(m)
	for g in groups:
		m.add_to_group(str(g))
	m.owner = scene_root
	_node_count += 1


func _build_markers(parent: Node3D) -> void:
	var spawns: Array = spec["spawns"]
	for i in range(spawns.size()):
		_marker(parent, "Spawn_%02d" % (i + 1),
			Vector3(float(spawns[i]["x"]), 0.0, float(spawns[i]["z"])), ["enemy_spawn"])

	var patrols: Array = spec["patrols"]
	for i in range(patrols.size()):
		_marker(parent, "Patrol_%02d" % (i + 1),
			Vector3(float(patrols[i]["x"]), 0.0, float(patrols[i]["z"])), ["enemy_patrol"])

	var covers: Array = spec["covers"]
	for i in range(covers.size()):
		_marker(parent, "Cover_%02d" % (i + 1),
			Vector3(float(covers[i]["x"]), 0.0, float(covers[i]["z"])), ["enemy_cover"])


func _pool_for(pool_name: String) -> String:
	if pool_name == "medical":
		return POOL_MEDICAL
	if pool_name == "highvalue":
		return POOL_HIGH
	if pool_name == "weapon":
		return "res://data/loot/pools/pool_weapon_supplies.tres"
	return POOL_BASIC


func _build_loot(loot_root: Node3D, ground_root: Node3D) -> void:
	var idx := 0
	for l in spec["loot"]:
		var pool_path := _pool_for(str(l.get("pool", "basic")))
		var props := {
			"pool": load(pool_path),
			"display_name": str(l["name"]),
		}
		var valuable := float(l.get("valuable", -1.0))
		if valuable >= 0.0:
			props["valuable_chance_override"] = valuable
		_add_instance("Loot_%02d_%s" % [idx, _san(str(l["name"]))], loot_root,
			"res://scenes/loot/loot_container.tscn",
			Vector3(float(l["x"]), float(l.get("y", 0.0)), float(l["z"])), 0.0, props)
		idx += 1

	idx = 0
	for g in spec["ground_spawns"]:
		var pool_path2 := _pool_for(str(g.get("pool", "basic")))
		_add_instance("Ground_%02d" % idx, ground_root,
			"res://scenes/loot/loot_spawn_point.tscn",
			Vector3(float(g["x"]), 0.0, float(g["z"])), 0.0, {"pool": load(pool_path2)})
		idx += 1


func _build_doors(parent: Node3D) -> void:
	for o in spec["openings"]:
		var kind := str(o.get("kind", "open"))
		if kind != "door" and kind != "gate":
			continue
		var axis := str(o["axis"])
		var fixed := float(o["fixed"])
		var a := float(o["start"])
		var b := float(o["end"])
		var oh := float(o.get("height", 2.4))
		var pos := Vector3((a + b) * 0.5, 0.0, fixed) if axis == "z" else Vector3(fixed, 0.0, (a + b) * 0.5)
		var rot := 0.0 if axis == "z" else 90.0
		var is_gate := kind == "gate"
		var label := str(o.get("name", "门禁" if is_gate else "门"))
		var props := {
			"display_name": label,
			"open_offset": Vector3(0.0, oh + 0.2, 0.0),
			"open_time": 0.5,
		}
		if is_gate:
			# 条件写在 spec 的 opening 里：required_item_id / min_total_level / required_flag / consume_key
			props["gate_id"] = str(o.get("gate_id", label))
			props["starts_open"] = bool(o.get("starts_open", false))
			props["required_item_id"] = str(o.get("required_item_id", ""))
			props["consume_key"] = bool(o.get("consume_key", false))
			props["min_total_level"] = int(o.get("min_total_level", 0))
			props["required_flag"] = str(o.get("required_flag", ""))
		else:
			props["starts_open"] = true
		var node := _add_instance(("Gate_" if is_gate else "Door_") + _san(label), parent,
			"res://scenes/world/access_gate.tscn" if is_gate else "res://scenes/world/door.tscn",
			pos, rot, props)
		if node == null:
			continue
		node.scale = Vector3(1.0, oh / 3.0, 1.0)
		var door_mat: Material = _surface(str(_theme.get("door", "")), "wb_wall")
		var dmi := node.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if dmi != null and door_mat != null:
			dmi.material_override = door_mat


func _build_extractions(parent: Node3D) -> void:
	var idx := 0
	for e in spec["extracts"]:
		var node := _add_instance("Extract_%02d_%s" % [idx, _san(str(e["name"]))], parent,
			"res://scenes/entities/extraction_zone.tscn",
			Vector3(float(e["x"]), float(e.get("y", 0.0)), float(e["z"])))
		idx += 1


# ============================================================ 保存

func _save_scene() -> void:
	if scene_root.get_parent() != null:
		scene_root.get_parent().remove_child(scene_root)
	var packed := PackedScene.new()
	var err := packed.pack(scene_root)
	if err != OK:
		push_error("PackedScene.pack 失败: " + str(err))
		quit(1)
		return
	err = ResourceSaver.save(packed, out_scene)
	if err != OK:
		push_error("保存场景失败: " + str(err))
		quit(1)
		return
	_postprocess_groups()
	print("[build] 已保存 " + out_scene)
	scene_root.free()


# PackedScene 在节点离开树后保存会丢掉 groups；这里把三个敌人点组的 groups 补回文本。
func _postprocess_groups() -> void:
	var txt := FileAccess.get_file_as_string(out_scene)
	var lines := txt.split("\n")
	var out := PackedStringArray()
	for line in lines:
		if line.begins_with("[node name=\"Spawn_") and line.contains("parent=\"Enemies\"") and not line.contains("groups="):
			line = line.substr(0, line.length() - 1) + " groups=[\"enemy_spawn\"]]"
		elif line.begins_with("[node name=\"Patrol_") and line.contains("parent=\"Enemies\"") and not line.contains("groups="):
			line = line.substr(0, line.length() - 1) + " groups=[\"enemy_patrol\"]]"
		elif line.begins_with("[node name=\"Cover_") and line.contains("parent=\"Enemies\"") and not line.contains("groups="):
			line = line.substr(0, line.length() - 1) + " groups=[\"enemy_cover\"]]"
		elif line.begins_with("[node name=\"Enemies\"") and line.contains("parent=\".\"") and not line.contains("groups="):
			line = line.substr(0, line.length() - 1) + " groups=[\"enemy_container\"]]"
		elif line.begins_with("[node name=\"Projectiles\"") and line.contains("parent=\".\"") and not line.contains("groups="):
			line = line.substr(0, line.length() - 1) + " groups=[\"projectiles\"]]"
		out.append(line)
	var fa := FileAccess.open(out_scene, FileAccess.WRITE)
	if fa != null:
		fa.store_string("\n".join(out))
		fa.close()
