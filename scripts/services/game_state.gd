extends Node

# GameState：持有唯一的 Profile，并负责一次 Raid 的“事务”。
#   基地出击 → begin_raid()        ：内存快照 + 磁盘备份 + 记录地图
#   局内     → 只改运行时内存，不写盘
#   撤离成功 → finish_raid(true)   ：把局内背包/武器同步回 Profile，然后写盘
#   死亡/超时 → finish_raid(false) ：用快照回滚，丢掉本次进图后获得的东西
# 另外负责：首次启动生成默认档案、把世界中的玩家数据同步进 Profile。

var profile: Profile
var current_map: MapData = null     # 本次出击的地图（仅局内有效，不持久化）
var active_save_slot: int = 0       # 当前使用的存档栏位（基地与 Raid 共用，避免撤离写错档）

var _snapshot: Profile = null
var _raid_slot: int = 0
var _raid_kills: int = 0


func _ready() -> void:
	profile = SaveSystem.load_profile(0)
	if profile == null:
		# 首次启动：建默认档案（带起始装备），方便直接进游戏验证闭环
		profile = _create_default_profile()
		SaveSystem.save(profile, 0)
		print("[GameState] 首次启动，已创建默认档案（含起始装备）")
	else:
		_ensure_profile_sane()
		print("[GameState] 已加载档案，version=%d" % profile.version)

	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)


func _on_enemy_killed() -> void:
	_raid_kills += 1
	if profile != null:
		TaskService.on_event("kill", "", 1, profile)


# ==================== Raid 事务 ====================

# 基地点击“出击”时调用：建立内存快照 + 磁盘备份，并记录本次地图。
func begin_raid(map: MapData, slot: int = -1) -> bool:
	if profile == null:
		push_error("GameState: begin_raid 时 profile 为空")
		return false
	if map == null:
		push_error("GameState: begin_raid 需要一张地图")
		return false

	if slot >= 0:
		active_save_slot = slot
	_raid_slot = active_save_slot
	# 先确保战役状态用的是本次栏位（不会清掉刚买好的保险单）
	TurnService._ensure_campaign()

	current_map = map
	_raid_kills = 0
	snapshot()
	if not SaveSystem.save(profile, _raid_slot):
		push_warning("GameState: 进图备份写盘失败，将只依赖内存快照")
	print("[GameState] 行动开始：%s（栏位 %d，快照与磁盘备份已建立）" % [map.display_name, _raid_slot])
	return true


# 一次 Raid 结束时调用（撤离成功 / 阵亡 / 超时 / 放弃）。
# failure_kind: death / timeout / abandon；只有 death 触发死亡掉落。
func finish_raid(success: bool, failure_kind: String = "death") -> Dictionary:
	var carried := _count_carried()
	var map_id: String = current_map.id if current_map != null else "map_graybox"
	var result := {
		"success": success,
		"items": carried.x,
		"value": carried.y,
		"kills": _raid_kills,
		"bonus": 0,
	}
	var world_lines: Array[String] = []

	if success:
		# 成功：把局内的背包与武器状态写回档案，再提交到磁盘
		sync_from_world()
		# 撤离津贴：保底 + 带出物估值比例（东西仍然留在背包里，可以回基地卖）
		var bonus: int = Economy.extraction_bonus(carried.y)
		profile.currency = int(profile.currency) + bonus
		result["bonus"] = bonus
		# 成功撤离会提升所有 NPC 的好感度（每个 NPC 的数值在 NpcData 里）
		ContentRegistry.add_extraction_affinity(profile)
		_apply_raid_stats(true)
		TurnService.end_insurance_policy()
		if profile != null:
			TaskService.on_event("extract", map_id, 1, profile)
			TaskService.on_event("extract_value", "", carried.y, profile)
		var raid_report: Dictionary = TurnService.advance_after_raid(map_id, {
			"success": true, "kind": "extract", "kills": _raid_kills, "value": carried.y,
		})
		for line in raid_report.get("lines", []):
			world_lines.append(str(line))
		SaveSystem.save(profile, _raid_slot)
		_snapshot = null
		print("[GameState] 撤离成功：战利品已提交到栏位 %d，津贴 ¥%d。" % [_raid_slot, bonus])
	else:
		# 失败：用进图快照回滚（内存），再记录失败统计
		if _snapshot != null:
			profile = _deep_copy(_snapshot)
			_snapshot = null
		else:
			var backup: Profile = SaveSystem.load_profile(_raid_slot)
			if backup != null:
				profile = backup
		# 只有阵亡才真的掉装备；超时/放弃保留装备
		if failure_kind == "death":
			world_lines = TurnService.handle_player_death(profile, map_id)
		else:
			TurnService.end_insurance_policy()
		_apply_raid_stats(false)
		var raid_lines: Array = TurnService.advance_after_raid(map_id, {
			"success": false, "kind": failure_kind, "kills": _raid_kills, "value": 0,
		}).get("lines", [])
		for line in raid_lines:
			world_lines.append(str(line))
		SaveSystem.save(profile, _raid_slot)
		print("[GameState] 行动失败（%s）：档案已回滚（栏位 %d）。" % [failure_kind, _raid_slot])

	result["raids"] = int(profile.stats.get("raids", 0))
	result["extractions"] = int(profile.stats.get("extractions", 0))
	result["currency"] = int(profile.currency)
	result["turn"] = TurnService.get_turn()
	result["failure_kind"] = "extract" if success else failure_kind
	result["world_lines"] = world_lines
	current_map = null
	return result


# 进入 Raid 前调用：深拷贝当前 Profile 到内存快照
func snapshot() -> void:
	_snapshot = _deep_copy(profile)


# 写盘并丢弃快照（不重新同步世界数据）
func commit() -> void:
	SaveSystem.save(profile)
	_snapshot = null


func has_snapshot() -> bool:
	return _snapshot != null


# 用快照还原（不写盘）
func rollback() -> void:
	if _snapshot == null:
		push_warning("GameState: rollback 时没有快照")
		return
	profile = _deep_copy(_snapshot)
	_snapshot = null


# ==================== 统计 ====================

func _apply_raid_stats(success: bool) -> void:
	profile.stats["raids"] = int(profile.stats.get("raids", 0)) + 1
	if success:
		profile.stats["extractions"] = int(profile.stats.get("extractions", 0)) + 1
	profile.stats["kills"] = int(profile.stats.get("kills", 0))
	prune_invalid_stacks(profile) + _raid_kills


func get_npc_affinity(npc_id: String) -> int:
	return int(profile.npc_affinity.get(npc_id, 0))


func add_npc_affinity(npc_id: String, amount: int) -> int:
	var npc: NpcData = ContentRegistry.get_npc(npc_id)
	var max_value: int = npc.max_affinity if npc != null else 10
	var value := clampi(get_npc_affinity(npc_id) + amount, 0, max_value)
	profile.npc_affinity[npc_id] = value
	return value


func _count_carried() -> Vector2i:
	# 结算用：局内背包里带了多少件、估值多少
	var items := 0
	var value := 0
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return Vector2i.ZERO
	for s in player.inventory.items:
		if s != null and s.item != null:
			items += s.count
			value += s.item.base_value * s.count
	return Vector2i(items, value)


# ==================== 默认档案 ====================

# 清理 count <= 0 / item 为空的物品堆（仓库、背包、武器槽、穿戴装备、容器内容递归）
# 返回移除的数量。仓库/背包里出现“×0”物品时先跑这个。
func prune_invalid_stacks(p: Profile = null) -> int:
	var target: Profile = p if p != null else profile
	if target == null:
		return 0
	var removed := 0
	removed += _prune_list(target.stash)
	removed += _prune_list(target.backpack)
	# 武器槽必须保留 4 个槽位：非法堆置 null，不缩短数组
	while target.equipped_weapons.size() < 4:
		target.equipped_weapons.append(null)
	for i in range(target.equipped_weapons.size()):
		var weapon_stack: ItemStack = target.equipped_weapons[i]
		if weapon_stack == null:
			continue
		if not _is_valid_stack(weapon_stack):
			target.equipped_weapons[i] = null
			removed += 1
			continue
		removed += _prune_contents(weapon_stack)
	if typeof(target.equipment) == TYPE_DICTIONARY:
		for slot_id in target.equipment.keys():
			var stack: ItemStack = target.equipment[slot_id]
			if not _is_valid_stack(stack):
				target.equipment.erase(slot_id)
				removed += 1
				continue
			removed += _prune_contents(stack)
	return removed


func _prune_list(list: Array) -> int:
	var removed := 0
	for i in range(list.size() - 1, -1, -1):
		var stack: ItemStack = list[i]
		if not _is_valid_stack(stack):
			list.remove_at(i)
			removed += 1
			continue
		removed += _prune_contents(stack)
	return removed


func _prune_contents(stack: ItemStack) -> int:
	if stack == null or stack.contents.is_empty():
		return 0
	var removed := 0
	for i in range(stack.contents.size() - 1, -1, -1):
		var child: ItemStack = stack.contents[i]
		if not _is_valid_stack(child):
			stack.contents.remove_at(i)
			removed += 1
			continue
		removed += _prune_contents(child)
	return removed


func _is_valid_stack(stack: ItemStack) -> bool:
	if stack == null or stack.item == null:
		return false
	return stack.count > 0

func _ensure_profile_sane() -> void:
	# 旧档可能不足 4 个武器槽，补齐（0/1 长枪，2 手枪，3 近战）
	while profile.equipped_weapons.size() < 4:
		profile.equipped_weapons.append(null)
	# 旧档可能把工具/套件塞进了武器槽：不合法的一律退回仓库
	for i in range(profile.equipped_weapons.size()):
		var equipped: ItemStack = profile.equipped_weapons[i]
		if equipped == null or equipped.item == null:
			continue
		var wd := equipped.item as WeaponData
		if wd == null:
			profile.stash.append(equipped)
			profile.equipped_weapons[i] = null
			continue
		if not AttachmentService.can_equip_to_slot(wd, i, equipped.weapon_state):
			profile.stash.append(equipped)
			profile.equipped_weapons[i] = null
			print("[GameState] 槽位 %d 不能放 %s，已退回仓库" % [i + 1, wd.display_name])
	if profile.unlocked_maps.is_empty():
		var maps: Array[String] = ["map_graybox"]
		profile.unlocked_maps = maps
	if typeof(profile.stats) != TYPE_DICTIONARY:
		profile.stats = {"raids": 0, "extractions": 0, "kills": 0}
	if typeof(profile.equipment) != TYPE_DICTIONARY:
		profile.equipment = {}
	if typeof(profile.station_tools) != TYPE_DICTIONARY:
		profile.station_tools = {}
	if not profile.station_tools.has("workbench"):
		var workbench: Array[String] = []
		for key in ["crafting", "gunsmithing"]:
			var id := str(profile.workbench_tools.get(key, ""))
			if id != "" and not workbench.has(id):
				workbench.append(id)
		profile.station_tools["workbench"] = workbench
	if not profile.station_tools.has("medical"):
		var medical: Array[String] = []
		if profile.medical_tool != "":
			medical.append(profile.medical_tool)
		profile.station_tools["medical"] = medical
	if typeof(profile.npc_affinity) != TYPE_DICTIONARY:
		profile.npc_affinity = {}
	if typeof(profile.dialogue_flags) != TYPE_DICTIONARY:
		profile.dialogue_flags = {}
	if typeof(profile.task_progress) != TYPE_DICTIONARY:
		profile.task_progress = {}
	TaskService.ensure_starter_tasks(profile)
	profile.stats["raids"] = int(profile.stats.get("raids", 0))
	profile.stats["extractions"] = int(profile.stats.get("extractions", 0))
	profile.stats["kills"] = int(profile.stats.get("kills", 0))
	prune_invalid_stacks(profile)


# 新游戏：生成默认档案并覆盖指定栏位
func create_new_profile(slot: int, difficulty: DifficultySettings = null) -> Profile:
	profile = _create_default_profile()
	if difficulty != null:
		profile.difficulty = difficulty.copy()
		profile.death_drop_mode = difficulty.death_drop_mode
	_ensure_profile_sane()
	active_save_slot = slot
	_raid_slot = slot
	_snapshot = null
	current_map = null
	SaveSystem.save(profile, slot)
	TurnService.reset_campaign(slot)
	print("[GameState] 新游戏：栏位 %d" % slot)
	return profile


func _create_default_profile() -> Profile:
	var p := Profile.new()
	p.difficulty = DifficultySettings.new()
	p.death_drop_mode = p.difficulty.death_drop_mode
	var maps: Array[String] = ["map_graybox"]
	p.unlocked_maps = maps

	# 起始装备：手枪放进短枪槽（2），近战测试武器放进近战槽（3）
	var pistol := _make_weapon_stack("pistol_m9")
	if pistol != null:
		p.equipped_weapons[2] = pistol

	var melee := _make_weapon_stack("melee_sanleng")
	if melee != null:
		p.equipped_weapons[3] = melee

	var ammo := _make_item_stack("ammo_9x19", 60)
	if ammo != null:
		p.backpack.append(ammo)

	# 新内容试玩：泵动霰弹枪 + 12 号霰弹放仓库
	var shotgun := _make_weapon_stack("shotgun_pump")
	if shotgun != null:
		p.stash.append(shotgun)
	var shells := _make_item_stack("ammo_12ga", 24)
	if shells != null:
		p.stash.append(shells)
	# 逐发装填演示：栓动步枪 + 7.62×51
	var bolt := _make_weapon_stack("bolt_rifle")
	if bolt != null:
		p.stash.append(bolt)
	var rifle_ammo := _make_item_stack("ammo_762x51", 30)
	if rifle_ammo != null:
		p.stash.append(rifle_ammo)

	var medkit := _make_item_stack("medkit", 1)
	if medkit != null:
		p.stash.append(medkit)

	var spare_ammo := _make_item_stack("ammo_9x19", 60)
	if spare_ammo != null:
		p.stash.append(spare_ammo)

	# 投掷物试玩：67 式、高爆、EMP
	for entry in [["type67_grenade", 2], ["he_grenade", 1], ["emp_grenade", 1]]:
		var g := _make_item_stack(str(entry[0]), int(entry[1]))
		if g != null:
			p.stash.append(g)

	var helmet := _make_item_stack("helmet_scav", 1)
	if helmet != null:
		p.stash.append(helmet)

	# 医疗终端测试内容：一个一级变异 + 两卷绷带
	var mutation := _make_item_stack("mut_iron_skin", 1)
	if mutation != null:
		p.stash.append(mutation)
	var bandages := _make_item_stack("bandage", 2)
	if bandages != null:
		p.stash.append(bandages)
	var surgery := _make_item_stack("surgery_kit", 1)
	if surgery != null:
		p.stash.append(surgery)
	for tool_id in ["tool_crafting_basic", "tool_gunsmithing_basic", "tool_medical_basic"]:
		var tool := _make_item_stack(tool_id, 1)
		if tool != null:
			p.stash.append(tool)

	TaskService.ensure_starter_tasks(p)
	return p


func _make_weapon_stack(id: String) -> ItemStack:
	var w := ContentRegistry.get_item(id) as WeaponData
	if w == null:
		push_warning("GameState: 找不到初始武器 " + id)
		return null
	var s := ItemStack.new()
	s.item = w
	s.count = 1
	s.weapon_state = WeaponState.new()
	s.weapon_state.magazine_ammo = w.max_ammo
	s.weapon_state.current_durability = w.max_durability
	s.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(w.caliber)
	return s


func _make_item_stack(id: String, count: int) -> ItemStack:
	var data: ItemData = ContentRegistry.get_item(id)
	if data == null:
		push_warning("GameState: 找不到初始物品 " + id)
		return null
	var s := ItemStack.new()
	s.item = data
	s.count = count
	return s


# ==================== 深拷贝 ====================

func _deep_copy(src: Profile) -> Profile:
	var dst := Profile.new()
	dst.version = Profile.VERSION
	dst.stash = _copy_stacks(src.stash, false)
	dst.equipped_weapons = _copy_stacks(src.equipped_weapons, true)
	dst.backpack = _copy_stacks(src.backpack, false)
	dst.skills = src.skills.duplicate(true)
	var body_mods: Array[String] = []
	body_mods.assign(src.body_modifications)
	dst.body_modifications = body_mods
	var blacked: Array[String] = []
	blacked.assign(src.blacked_parts)
	dst.blacked_parts = blacked
	var known: Array[String] = []
	known.assign(src.known_recipes)
	dst.known_recipes = known
	dst.workbench_tools = src.workbench_tools.duplicate(true)
	dst.station_tools = _copy_station_tools(src.station_tools)
	dst.workbench_tier = src.workbench_tier
	dst.medical_tool = src.medical_tool

	# 类型化数组 Array[String] 用 assign 转换
	var maps: Array[String] = []
	maps.assign(src.unlocked_maps)
	dst.unlocked_maps = maps

	dst.currency = src.currency
	dst.death_drop_mode = src.death_drop_mode
	dst.difficulty = src.get_difficulty().copy()
	dst.npc_affinity = src.npc_affinity.duplicate(true)
	dst.dialogue_flags = src.dialogue_flags.duplicate(true)
	dst.stats = src.stats.duplicate(true)
	var active_tasks: Array[String] = []
	active_tasks.assign(src.active_tasks)
	dst.active_tasks = active_tasks
	var completed_tasks: Array[String] = []
	completed_tasks.assign(src.completed_tasks)
	dst.completed_tasks = completed_tasks
	dst.task_progress = src.task_progress.duplicate(true)
	var quick: Array[String] = []
	quick.assign(src.quick_items)
	while quick.size() < 10:
		quick.append("")
	if quick.size() > 10:
		quick.resize(10)
	dst.quick_items = quick
	dst.equipment = _copy_equipment(src.equipment)
	return dst


func _copy_station_tools(src: Dictionary) -> Dictionary:
	var out := {"workbench": [], "medical": []}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for key in ["workbench", "medical"]:
		var list: Array[String] = []
		var ids = src.get(key, [])
		if typeof(ids) == TYPE_ARRAY:
			for id in ids:
				var tool_id := str(id)
				if tool_id != "" and not list.has(tool_id):
					list.append(tool_id)
		out[key] = list
	return out


func _copy_equipment(equipment: Dictionary) -> Dictionary:
	var out := {}
	if typeof(equipment) != TYPE_DICTIONARY:
		return out
	for slot_id in equipment:
		var stack = equipment[slot_id]
		if stack is ItemStack:
			out[str(slot_id)] = _copy_stack(stack)
	return out


func _copy_stacks(arr: Array, allow_null: bool) -> Array[ItemStack]:
	var tmp: Array = []
	for s in arr:
		if s == null:
			if allow_null:
				tmp.append(null)
			continue
		tmp.append(_copy_stack(s))
	var out: Array[ItemStack] = []
	out.assign(tmp)
	return out


# ==================== 单条 ItemStack 拷贝 ====================
# 注意：ItemData 是共享静态资源，不拷贝；只拷贝 count 和 weapon_state
func _copy_stack(s: ItemStack) -> ItemStack:
	var dst := ItemStack.new()
	dst.item = s.item
	dst.count = s.count
	dst.durability = s.durability
	if s.weapon_state != null:
		dst.weapon_state = s.weapon_state.copy()
	for child in s.contents:
		if child != null:
			dst.contents.append(_copy_stack(child))
	return dst


# ==================== 把局内玩家身上的东西同步到档案 ====================
func sync_from_world() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.inventory != null:
		profile.backpack = _copy_stacks(player.inventory.items, false)
		print("[同步] 背包物品已同步，数量：", profile.backpack.size())

	var wc := get_tree().get_first_node_in_group("weapon_controller")
	if wc != null and wc._slots != null:
		profile.equipped_weapons = _copy_stacks(wc._slots, true)
		print("[同步] 武器槽已同步")

	# 技能经验目前只存在 SkillSystem 组件里，撤离/保存时必须带出来
	var ss := get_tree().get_first_node_in_group("skill_system")
	if ss != null and ss.has_method("export_skills"):
		profile.skills = ss.export_skills()
		print("[同步] 技能数据已同步")

	# 玩家身上的服装/头盔/弹挂（武器仍由 WeaponController 的 3 个槽位同步）
	if player != null:
		var eq = player.get_node_or_null("EquipmentComponent")
		if eq != null and eq.has_method("to_dict"):
			profile.equipment = _copy_equipment(eq.to_dict())
			print("[同步] 装备栏已同步")
