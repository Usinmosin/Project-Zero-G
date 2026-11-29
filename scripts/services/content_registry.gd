extends Node

# ==================== ContentRegistry（P10-A）====================
# 内容注册表：给每个物品一个命名空间 id，例如 core:pistol_m9。
# - 现有 .tres 的 id 仍然是短 id（pistol_m9），注册时自动加 core: 前缀
# - 旧存档里的短 id 继续可读（别名解析）
# - 新存档写入完整 id（item_id = "core:pistol_m9"）
# - 未来 Mod 可以 register_item(item, "modid")，不需要改游戏代码
#
# 旧代码直接调用 ContentRegistry.get_item()/all_ids() 等；物品/技能/NPC 都在这里。

const CORE_NAMESPACE := "core"
const ITEM_DIRS := ["res://data/items/", "res://data/weapons/", "res://data/attachments/", "res://data/body_modifications/"]
# 旧口径 id → 新口径 id（老存档/旧 Mod 引用兼容；9mm→9x19、762→762x39）
const LEGACY_ITEM_ALIASES := {
	"ammo_9mm": "ammo_9x19",
	"ammo_9mm_ap": "ammo_9x19_ap",
	"ammo_9mm_hollow": "ammo_9x19_hollow",
	"ammo_9mm_toxic": "ammo_9x19_toxic",
	"ammo_762": "ammo_762x39",
	"ammo_762_ap": "ammo_762x39_ap",
	"ammo_762_emp": "ammo_762x39_emp",
	"ammo_762_incendiary": "ammo_762x39_incendiary",
	"melee_test_blade": "melee_sanleng",
}
const ENEMY_DIR := "res://data/enemies/"
const MAP_DIR := "res://data/maps/"
const NPC_DIR := "res://data/npcs/"
const LOOT_DIR := "res://data/loot/"
const EQUIPMENT_DIR := "res://data/equipment/"
const SKILL_DIR := "res://data/skills/"
const BODY_MOD_DIR := "res://data/body_modifications/"

var _items: Dictionary = {}        # full_id -> ItemData
var _aliases: Dictionary = {}      # base_id -> full_id（唯一时）
var _item_ids: Dictionary = {}     # ItemData 实例 -> full_id
var _ambiguous: Array[String] = [] # 多个命名空间重复的 base id

# 其它内容类型：kind -> {full_id: Resource}
var _content: Dictionary = {
	"enemies": {},
	"maps": {},
	"npcs": {},
	"loot": {},
	"equipment": {},
	"skills": {},
	"body_mods": {},
}
var _content_aliases: Dictionary = {"enemies": {}, "maps": {}, "npcs": {}, "loot": {}, "equipment": {}, "skills": {}, "body_mods": {}}
var _content_ids: Dictionary = {"enemies": {}, "maps": {}, "npcs": {}, "loot": {}, "equipment": {}, "skills": {}, "body_mods": {}}
var _content_ambiguous: Dictionary = {"enemies": [], "maps": [], "npcs": [], "loot": [], "equipment": [], "skills": [], "body_mods": []}

# 排序结果缓存：kind -> 已排好的 Array。内容只在启动扫描/Mod 注册时变化，
# 图鉴/商人/背包反复打开不需要每次重排。注册新内容时按 kind 置脏。
var _sorted_cache: Dictionary = {}


func _invalidate_sorted_cache(kind: String = "") -> void:
	if kind == "":
		_sorted_cache.clear()
	else:
		_sorted_cache.erase(kind)


func _ready() -> void:
	for path in ITEM_DIRS:
		_scan_dir(path, CORE_NAMESPACE)
	_register_legacy_item_aliases()
	_scan_content_dir(ENEMY_DIR, "enemies")
	_scan_content_dir(MAP_DIR, "maps")
	_scan_content_dir(NPC_DIR, "npcs")
	_scan_content_dir(LOOT_DIR, "loot")
	_scan_content_dir(EQUIPMENT_DIR, "equipment")
	_scan_content_dir(SKILL_DIR, "skills")
	_scan_content_dir(BODY_MOD_DIR, "body_mods")
	_scan_mods()
	ModLoader.run_scripts()
	print("[ContentRegistry] 物品 %d / 敌人 %d / 地图 %d / NPC %d / 掉落表 %d / 装备布局 %d / 技能 %d / 身体改造 %d" % [
		_items.size(),
		_content["enemies"].size(),
		_content["maps"].size(),
		_content["npcs"].size(),
		_content["loot"].size(),
		_content["equipment"].size(),
		_content["skills"].size(),
		_content["body_mods"].size(),
	])


# 注册一个物品；namespace 默认 core，Mod 传自己的 id
func register_item(item: ItemData, p_namespace: String = CORE_NAMESPACE) -> bool:
	if item == null or item.id == "":
		push_warning("ContentRegistry: 物品缺少 id")
		return false

	var full_id := item.id
	var base_id := item.id
	if item.id.contains(":"):
		full_id = item.id
		base_id = item.id.get_slice(":", 1)
	else:
		full_id = p_namespace + ":" + item.id

	if _items.has(full_id):
		push_warning("ContentRegistry: 完整 id 重复 '%s'" % full_id)
		return false

	_items[full_id] = item
	_item_ids[item] = full_id

	# 短 id 别名：只有唯一时可用，避免 core 和 mod 同名物品互相覆盖
	if not base_id.is_empty():
		if _aliases.has(base_id) and _aliases[base_id] != full_id:
			if not _ambiguous.has(base_id):
				_ambiguous.append(base_id)
			_aliases.erase(base_id)
		elif not _ambiguous.has(base_id):
			_aliases[base_id] = full_id

	_invalidate_sorted_cache("items")
	return true


# 旧口径 id 注册成别名，老存档里的 ammo_9mm 之类仍能查到新物品
func _register_legacy_item_aliases() -> void:
	for old_id in LEGACY_ITEM_ALIASES.keys():
		var new_id: String = LEGACY_ITEM_ALIASES[old_id]
		var full := CORE_NAMESPACE + ":" + new_id
		if _items.has(full):
			register_alias(old_id, full)


# 给一个完整 id 增加别名（未来 Mod 兼容旧 id 用）
func register_alias(alias: String, full_id: String) -> void:
	if alias.is_empty() or full_id.is_empty():
		return
	if _aliases.has(alias) and _aliases[alias] != full_id:
		if not _ambiguous.has(alias):
			_ambiguous.append(alias)
		_aliases.erase(alias)
		return
	if not _ambiguous.has(alias):
		_aliases[alias] = full_id


func canonical_id(id: String) -> String:
	if id.is_empty():
		return ""
	if id.contains(":"):
		return id
	if _ambiguous.has(id):
		return ""
	var full := str(_aliases.get(id, ""))
	if not full.is_empty():
		return full
	return CORE_NAMESPACE + ":" + id


# 用 ItemData 实例查完整 id，避免短 id 冲突时猜错命名空间
func canonical_id_for_item(item: ItemData) -> String:
	if item == null:
		return ""
	var full := str(_item_ids.get(item, ""))
	if not full.is_empty():
		return full
	return canonical_id(item.id)


func get_item(id: String) -> ItemData:
	if id.is_empty():
		return null
	if _items.has(id):
		return _items[id]
	if id.contains(":"):
		return null
	if _ambiguous.has(id):
		return null
	var full := str(_aliases.get(id, ""))
	if not full.is_empty():
		return _items.get(full)
	return _items.get(CORE_NAMESPACE + ":" + id)


func has_item(id: String) -> bool:
	return get_item(id) != null


func all_ids() -> Array:
	return _items.keys()


# 按口径找默认弹药；返回短 id（背包里的 item.id 是短 id，换弹逻辑沿用它）
func find_ammo_id_for_caliber(caliber: String) -> String:
	if caliber == "":
		return ""
	var fallback := ""
	for item in _items.values():
		if item is AmmoData and item.caliber == caliber:
			if item.is_default:
				return item.id
			if fallback == "":
				fallback = item.id
	return fallback


# 同口径全部弹种；默认弹排最前
func get_ammo_ids_for_caliber(caliber: String) -> Array[String]:
	var out: Array[String] = []
	if caliber == "":
		return out
	var default_id := ""
	for item in _items.values():
		if item is AmmoData and item.caliber == caliber:
			if item.is_default:
				default_id = item.id
			else:
				out.append(item.id)
	out.sort()
	if default_id != "":
		out.push_front(default_id)
	return out


func get_all_items() -> Array[ItemData]:
	if not _sorted_cache.has("items"):
		var built: Array[ItemData] = []
		for item in _items.values():
			if item is ItemData:
				built.append(item)
		built.sort_custom(func(a: ItemData, b: ItemData): return a.display_name < b.display_name)
		_sorted_cache["items"] = built
	var out: Array[ItemData] = []
	out.assign(_sorted_cache["items"])
	return out


# ==================== 其它内容类型（P10-B）====================
# kind: enemies / maps / npcs / loot / equipment

func register_content(kind: String, resource: Resource, base_id: String, p_namespace: String = CORE_NAMESPACE) -> bool:
	if resource == null or base_id == "":
		push_warning("ContentRegistry: %s 内容缺少 id" % kind)
		return false
	if not _content.has(kind):
		push_warning("ContentRegistry: 未知内容类型 " + kind)
		return false

	var table: Dictionary = _content[kind]
	var aliases: Dictionary = _content_aliases[kind]
	var ids: Dictionary = _content_ids[kind]
	var ambiguous: Array = _content_ambiguous[kind]

	var full_id := base_id
	if base_id.contains(":"):
		full_id = base_id
		base_id = base_id.get_slice(":", 1)
	else:
		full_id = p_namespace + ":" + base_id

	if table.has(full_id):
		push_warning("ContentRegistry: %s 完整 id 重复 '%s'" % [kind, full_id])
		return false

	table[full_id] = resource
	ids[resource] = full_id

	if not base_id.is_empty():
		if aliases.has(base_id) and aliases[base_id] != full_id:
			if not ambiguous.has(base_id):
				ambiguous.append(base_id)
			aliases.erase(base_id)
		elif not ambiguous.has(base_id):
			aliases[base_id] = full_id

	_content[kind] = table
	_content_aliases[kind] = aliases
	_content_ids[kind] = ids
	_content_ambiguous[kind] = ambiguous
	_invalidate_sorted_cache(kind)
	return true


func get_content(kind: String, id: String) -> Resource:
	if id.is_empty() or not _content.has(kind):
		return null
	var table: Dictionary = _content[kind]
	if table.has(id):
		return table[id]
	if id.contains(":"):
		return null
	var ambiguous: Array = _content_ambiguous.get(kind, [])
	if ambiguous.has(id):
		return null
	var aliases: Dictionary = _content_aliases.get(kind, {})
	var full := str(aliases.get(id, ""))
	if not full.is_empty():
		return table.get(full)
	return table.get(CORE_NAMESPACE + ":" + id)


func all_content(kind: String) -> Array:
	if not _content.has(kind):
		return []
	var table: Dictionary = _content[kind]
	return table.values()


func canonical_content_id(kind: String, id: String) -> String:
	if id.is_empty() or not _content.has(kind):
		return ""
	if id.contains(":"):
		return id
	var ambiguous: Array = _content_ambiguous.get(kind, [])
	if ambiguous.has(id):
		return ""
	var aliases: Dictionary = _content_aliases.get(kind, {})
	var full := str(aliases.get(id, ""))
	if not full.is_empty():
		return full
	return CORE_NAMESPACE + ":" + id


func canonical_content_id_for_resource(kind: String, resource: Resource) -> String:
	if resource == null or not _content.has(kind):
		return ""
	var ids: Dictionary = _content_ids.get(kind, {})
	return str(ids.get(resource, ""))


func content_count(kind: String) -> int:
	var table: Dictionary = _content.get(kind, {})
	return table.size()


func get_map(id: String) -> MapData:
	return get_content("maps", id) as MapData


func all_maps() -> Array[MapData]:
	if not _sorted_cache.has("maps"):
		var built: Array[MapData] = []
		for res in all_content("maps"):
			if res is MapData:
				built.append(res)
		built.sort_custom(func(a: MapData, b: MapData) -> bool:
			if a.min_level != b.min_level:
				return a.min_level < b.min_level
			return a.id < b.id
		)
		_sorted_cache["maps"] = built
	var out: Array[MapData] = []
	out.assign(_sorted_cache["maps"])
	return out


func get_enemy(id: String) -> EnemyData:
	return get_content("enemies", id) as EnemyData


func all_enemies() -> Array[EnemyData]:
	if not _sorted_cache.has("enemies"):
		var built: Array[EnemyData] = []
		for res in all_content("enemies"):
			if res is EnemyData:
				built.append(res)
		built.sort_custom(func(a: EnemyData, b: EnemyData): return a.id < b.id)
		_sorted_cache["enemies"] = built
	var out: Array[EnemyData] = []
	out.assign(_sorted_cache["enemies"])
	return out


func get_npc(id: String) -> NpcData:
	return get_content("npcs", id) as NpcData


func all_npcs() -> Array[NpcData]:
	if not _sorted_cache.has("npcs"):
		var built: Array[NpcData] = []
		for res in all_content("npcs"):
			if res is NpcData:
				built.append(res)
		built.sort_custom(func(a: NpcData, b: NpcData) -> bool:
			if a.order != b.order:
				return a.order < b.order
			return a.id < b.id
		)
		_sorted_cache["npcs"] = built
	var out: Array[NpcData] = []
	out.assign(_sorted_cache["npcs"])
	return out


# 撤离成功后给所有 NPC 加好感度（数值在 NpcData 里）
func add_extraction_affinity(profile: Profile) -> void:
	if profile == null:
		return
	for npc in all_npcs():
		var current := int(profile.npc_affinity.get(npc.id, 0))
		profile.npc_affinity[npc.id] = clampi(current + npc.affinity_per_extraction, 0, npc.max_affinity)


func get_loot_table(id: String) -> LootTableData:
	return get_content("loot", id) as LootTableData


func all_loot_tables() -> Array[LootTableData]:
	if not _sorted_cache.has("loot"):
		var built: Array[LootTableData] = []
		for res in all_content("loot"):
			if res is LootTableData:
				built.append(res)
		built.sort_custom(func(a: LootTableData, b: LootTableData): return a.id < b.id)
		_sorted_cache["loot"] = built
	var out: Array[LootTableData] = []
	out.assign(_sorted_cache["loot"])
	return out


func get_equipment_layout(id: String) -> EquipmentLayoutData:
	return get_content("equipment", id) as EquipmentLayoutData


func all_equipment_layouts() -> Array[EquipmentLayoutData]:
	if not _sorted_cache.has("equipment"):
		var built: Array[EquipmentLayoutData] = []
		for res in all_content("equipment"):
			if res is EquipmentLayoutData:
				built.append(res)
		_sorted_cache["equipment"] = built
	var out: Array[EquipmentLayoutData] = []
	out.assign(_sorted_cache["equipment"])
	return out


func get_skill(id: String) -> SkillData:
	return get_content("skills", id) as SkillData


func all_skills() -> Array[SkillData]:
	if not _sorted_cache.has("skills"):
		var built: Array[SkillData] = []
		for res in all_content("skills"):
			if res is SkillData:
				built.append(res)
		built.sort_custom(func(a: SkillData, b: SkillData): return a.id < b.id)
		_sorted_cache["skills"] = built
	var out: Array[SkillData] = []
	out.assign(_sorted_cache["skills"])
	return out


func get_body_mod(id: String) -> BodyModifierData:
	return get_content("body_mods", id) as BodyModifierData


func all_body_mods() -> Array[BodyModifierData]:
	if not _sorted_cache.has("body_mods"):
		var built: Array[BodyModifierData] = []
		for res in all_content("body_mods"):
			if res is BodyModifierData:
				built.append(res)
		built.sort_custom(func(a: BodyModifierData, b: BodyModifierData): return a.id < b.id)
		_sorted_cache["body_mods"] = built
	var out: Array[BodyModifierData] = []
	out.assign(_sorted_cache["body_mods"])
	return out


func skill_display_name(id: String) -> String:
	var skill := get_skill(id)
	return skill.display_name if skill != null else id


func namespace_of(id: String) -> String:
	var full := canonical_id(id)
	if full.contains(":"):
		return full.get_slice(":", 0)
	return CORE_NAMESPACE


func base_id_of(id: String) -> String:
	if id.contains(":"):
		return id.get_slice(":", 1)
	return id


# ==================== 数据 Mod（P1）====================
# ModLoader 只发现包；这里按命名空间扫描包内的 data/ 目录。
func _scan_mods() -> void:
	if not is_instance_valid(ModLoader):
		return
	for mod in ModLoader.mods:
		var mod_id := str(mod.get("id", ""))
		var root_path := str(mod.get("root", ""))
		if mod_id == "" or root_path == "":
			continue
		for sub in ["items", "weapons", "attachments", "body_modifications"]:
			var item_dir: String = str(root_path) + "data/" + sub + "/"
			if DirAccess.dir_exists_absolute(item_dir):
				_scan_dir(item_dir, mod_id)
		for entry in [["enemies", "enemies"], ["maps", "maps"], ["npcs", "npcs"],
				["loot", "loot"], ["equipment", "equipment"], ["skills", "skills"],
				["body_modifications", "body_mods"]]:
			var content_dir: String = str(root_path) + "data/" + entry[0] + "/"
			if DirAccess.dir_exists_absolute(content_dir):
				_scan_content_dir(content_dir, entry[1], mod_id)
		_resolve_mod_map_scenes(mod_id, str(root_path))
		print("[ContentRegistry] 已扫描 Mod：%s（%s）" % [mod_id, root_path])

# Mod 地图用 scene_path（相对包根）而不是写死 user:// 或 res:// 路径
func _resolve_mod_map_scenes(mod_id: String, root_path: String) -> void:
	var table: Dictionary = _content.get("maps", {})
	for key in table.keys():
		if not str(key).begins_with(mod_id + ":"):
			continue
		var map = table[key]
		if not (map is MapData):
			continue
		if map.scene_path == "":
			continue
		var scene_file: String = str(root_path) + map.scene_path
		var packed = load(scene_file)
		if packed is PackedScene:
			map.scene = packed
		else:
			push_warning("ContentRegistry: Mod 地图场景加载失败 %s" % scene_file)

func _scan_dir(path: String, p_namespace: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("ContentRegistry: 目录不存在 " + path)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_scan_dir(path + fname + "/", p_namespace)
		elif _is_resource_file(fname):
			_register_path(path + _logical_resource_name(fname), p_namespace)
		fname = dir.get_next()
	dir.list_dir_end()


# 导出后的 PCK 会把资源列成 xxx.tres.remap；扫描时要还原成逻辑路径
func _is_resource_file(fname: String) -> bool:
	var logical := fname.trim_suffix(".remap")
	return logical.ends_with(".tres") or logical.ends_with(".res")


func _logical_resource_name(fname: String) -> String:
	return fname.trim_suffix(".remap")


func _register_path(full_path: String, p_namespace: String) -> void:
	var res := load(full_path)
	if res == null:
		if p_namespace != CORE_NAMESPACE:
			push_warning("ContentRegistry: Mod 资源加载失败 %s" % full_path)
		return
	if res is ItemData:
		# Mod 物品没有自带图标时，用 mod.json 里声明的包图标（支持 user:// 外部图片）
		if p_namespace != CORE_NAMESPACE and res.icon == null:
			res.icon = ModLoader.get_icon(p_namespace)
		register_item(res, p_namespace)


# ==================== 内容扫描（P10-B）====================

func _scan_content_dir(path: String, kind: String, p_namespace: String = CORE_NAMESPACE) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("ContentRegistry: 目录不存在 " + path)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_scan_content_dir(path + fname + "/", kind, p_namespace)
		elif _is_resource_file(fname):
			_register_content_path(path + _logical_resource_name(fname), kind, p_namespace)
		fname = dir.get_next()
	dir.list_dir_end()


func _register_content_path(full_path: String, kind: String, p_namespace: String = CORE_NAMESPACE) -> void:
	var res := load(full_path)
	if res == null:
		return
	match kind:
		"enemies":
			if res is EnemyData:
				register_content(kind, res, res.id, p_namespace)
		"maps":
			if res is MapData:
				register_content(kind, res, res.id, p_namespace)
		"npcs":
			if res is NpcData:
				register_content(kind, res, res.id, p_namespace)
		"loot":
			if res is LootTableData:
				register_content(kind, res, res.id, p_namespace)
		"equipment":
			if res is EquipmentLayoutData:
				register_content(kind, res, res.id, p_namespace)
		"skills":
			if res is SkillData:
				register_content(kind, res, res.id, p_namespace)
		"body_mods":
			if res is BodyModifierData:
				register_content(kind, res, res.id, p_namespace)
