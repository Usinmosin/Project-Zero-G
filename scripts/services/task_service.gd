class_name TaskService

# 数据驱动任务：扫描 data/tasks/*.tres，维护 Profile 的 active/completed/progress。
# 事件入口：on_event(type, target, amount, profile)。

const TASK_DIR := "res://data/tasks/"

static var _cache: Dictionary = {}
static var _loaded: bool = false


static func all_tasks() -> Array[TaskData]:
	_load_all()
	var out: Array[TaskData] = []
	for task in _cache.values():
		if task is TaskData:
			out.append(task)
	out.sort_custom(func(a: TaskData, b: TaskData) -> bool:
		if a.order == b.order:
			return a.id < b.id
		return a.order < b.order
	)
	return out


static func get_task(task_id: String) -> TaskData:
	_load_all()
	return _cache.get(task_id)


static func _load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open(TASK_DIR)
	if dir == null:
		push_warning("TaskService: 找不到 " + TASK_DIR)
		return
	for f in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var task := ResourceLoader.load(TASK_DIR + f) as TaskData
		if task == null or task.id == "":
			continue
		_cache[task.id] = task


static func ensure_starter_tasks(profile: Profile) -> void:
	if profile == null:
		return
	for task in all_tasks():
		if not task.auto_start:
			continue
		if profile.completed_tasks.has(task.id) or profile.active_tasks.has(task.id):
			continue
		if task.prerequisite_task != "" and not profile.completed_tasks.has(task.prerequisite_task):
			continue
		profile.active_tasks.append(task.id)


static func active_tasks(profile: Profile) -> Array[TaskData]:
	var out: Array[TaskData] = []
	if profile == null:
		return out
	for task_id in profile.active_tasks:
		var task := get_task(task_id)
		if task != null:
			out.append(task)
	return out


static func completed_tasks(profile: Profile) -> Array[TaskData]:
	var out: Array[TaskData] = []
	if profile == null:
		return out
	for task_id in profile.completed_tasks:
		var task := get_task(task_id)
		if task != null:
			out.append(task)
	return out


static func count(profile: Profile, task_id: String, objective_index: int) -> int:
	if profile == null:
		return 0
	var task_progress: Dictionary = profile.task_progress.get(task_id, {})
	return int(task_progress.get(str(objective_index), 0))


static func objective_complete(profile: Profile, task: TaskData, index: int) -> bool:
	if task == null or index < 0 or index >= task.objectives.size():
		return false
	var objective: TaskObjectiveData = task.objectives[index]
	return count(profile, task.id, index) >= maxi(objective.required, 1)


static func task_complete(profile: Profile, task: TaskData) -> bool:
	if task == null:
		return false
	for i in range(task.objectives.size()):
		if not objective_complete(profile, task, i):
			return false
	return true


static func on_event(type: String, target: String, amount: int, profile: Profile = null) -> bool:
	if profile == null:
		profile = GameState.profile
	if profile == null or amount <= 0:
		return false
	var changed := false
	for task_id in profile.active_tasks:
		var task := get_task(task_id)
		if task == null:
			continue
		var task_progress: Dictionary = profile.task_progress.get(task_id, {})
		for i in range(task.objectives.size()):
			var objective: TaskObjectiveData = task.objectives[i]
			if objective == null or objective.type != type:
				continue
			if objective.target != "" and objective.target != target and not target.ends_with(":" + objective.target):
				continue
			var key := str(i)
			var before := int(task_progress.get(key, 0))
			var after := mini(before + amount, maxi(objective.required, 1))
			if after != before:
				task_progress[key] = after
				changed = true
		profile.task_progress[task_id] = task_progress
	return changed


static func claim(profile: Profile, task_id: String) -> Dictionary:
	var result := {"ok": false, "messages": []}
	if profile == null:
		return result
	var task := get_task(task_id)
	if task == null or not profile.active_tasks.has(task_id):
		return result
	if not task_complete(profile, task):
		return result

	profile.active_tasks.erase(task_id)
	profile.completed_tasks.append(task_id)
	result["ok"] = true

	if task.reward_currency != 0:
		profile.currency = int(profile.currency) + task.reward_currency
		result["messages"].append("资金 +¥%d" % task.reward_currency)
	for reward in task.reward_items:
		if reward == null or reward.item_id == "":
			continue
		var item := ContentRegistry.get_item(reward.item_id)
		if item == null:
			continue
		_add_item(item, maxi(reward.count, 1), profile)
		result["messages"].append("%s ×%d" % [item.display_name, maxi(reward.count, 1)])
	if task.reward_affinity_npc != "" and task.reward_affinity != 0:
		GameState.add_npc_affinity(task.reward_affinity_npc, task.reward_affinity)
		result["messages"].append("好感度 +%d" % task.reward_affinity)

	ensure_starter_tasks(profile)
	return result


static func _add_item(item: ItemData, count: int, profile: Profile) -> void:
	var remaining := count
	if item.max_stack > 1:
		for stack in profile.stash:
			if stack == null or stack.item == null or stack.item.id != item.id:
				continue
			var room := int(item.max_stack) - int(stack.count)
			if room <= 0:
				continue
			var moved := mini(room, remaining)
			stack.count += moved
			remaining -= moved
			if remaining <= 0:
				return
	while remaining > 0:
		var stack := ItemStack.new()
		stack.item = item
		stack.count = mini(maxi(item.max_stack, 1), remaining)
		if item is WeaponData:
			var weapon := item as WeaponData
			stack.count = 1
			stack.weapon_state = WeaponState.new()
			stack.weapon_state.magazine_ammo = weapon.max_ammo
			stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(weapon.caliber)
			stack.weapon_state.current_durability = weapon.max_durability
		profile.stash.append(stack)
		remaining -= stack.count
