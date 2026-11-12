extends Node
class_name SkillSystem

# 【数据驱动核心】在 Godot 编辑器里，可以把写好的 SkillData 直接拖进这个数组！
# 权威来源是 ContentRegistry（data/skills/ 命名空间）；这个导出数组保留作兼容覆盖。
@export var all_skills: Array[SkillData] = []

# 运行时结构：{"shooting": {"level": 1, "exp": 0.0, "data": SkillData}}
var skills: Dictionary = {}


func _ready() -> void:
	add_to_group("skill_system")

	# 编辑器里手动拖进来的（旧方式，保留兼容）
	for data in all_skills:
		_register_skill(data)

	# 权威来源：ContentRegistry 扫描 data/skills/，含基础技能 + 武器标签技能
	for data in ContentRegistry.all_skills():
		_register_skill(data)

	print("[技能系统] 已加载 %d 个技能" % skills.size())

	# 【P8】从档案恢复等级与经验（技能是跨局持久的，必须存进 Profile）
	_restore_from_profile()

	if not EventBus.skill_exp_gained.is_connected(_on_skill_exp_gained):
		EventBus.skill_exp_gained.connect(_on_skill_exp_gained)
	# 战斗事件转为射击经验
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)


func _register_skill(data: SkillData) -> void:
	if data == null or data.id == "" or skills.has(data.id):
		return
	skills[data.id] = {"level": 1, "exp": 0.0, "data": data}


# 武器标签经验：tag 与 SkillData.id 同名
func add_weapon_tag_exp(tag: String, base_amount: float, multiplier: float = 1.0) -> void:
	if tag == "" or multiplier <= 0.0:
		return
	_on_skill_exp_gained(tag, base_amount * multiplier)


func _restore_from_profile() -> void:
	if GameState.profile == null:
		return
	var saved = GameState.profile.skills
	if typeof(saved) != TYPE_DICTIONARY:
		return
	for id in skills:
		if not saved.has(id):
			continue
		var entry = saved[id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var max_level: int = int(skills[id]["data"].max_level)
		skills[id]["level"] = clampi(int(entry.get("level", 1)), 1, max_level)
		skills[id]["exp"] = maxf(float(entry.get("exp", 0.0)), 0.0)
		print("[技能系统] 恢复 %s：等级 %d，经验 %.1f" % [id, skills[id]["level"], skills[id]["exp"]])


# 供 GameState 在撤离/保存时调用，只导出可序列化的字段
func export_skills() -> Dictionary:
	var out := {}
	for id in skills:
		out[id] = {
			"level": int(skills[id]["level"]),
			"exp": float(skills[id]["exp"]),
		}
	return out


# 【新增】命中敌人加经验
func _on_enemy_hit() -> void:
	if _is_melee_equipped():
		_on_skill_exp_gained("melee", 2.0)
	else:
		_on_skill_exp_gained("shooting", 2.0)


# 【新增】击杀敌人加大量经验
func _on_enemy_killed() -> void:
	if _is_melee_equipped():
		_on_skill_exp_gained("melee", 25.0)
	else:
		_on_skill_exp_gained("shooting", 25.0)


func _is_melee_equipped() -> bool:
	var wc = get_tree().get_first_node_in_group("weapon_controller")
	if wc == null or not wc.has_method("get_current_weapon"):
		return false
	var weapon: WeaponData = wc.get_current_weapon()
	return weapon != null and weapon.is_melee()


# 获取单个技能的当前等级
func get_skill_level(skill_id: String) -> int:
	if skills.has(skill_id):
		return skills[skill_id].level
	return 1


# 获取玩家总等级（所有技能等级之和）
func get_total_level() -> int:
	var total: int = 0
	for skill_id in skills:
		total += skills[skill_id].level
	return total


func _on_skill_exp_gained(skill_id: String, amount: float) -> void:
	if not skills.has(skill_id):
		return

	var skill = skills[skill_id]
	if skill.level >= skill.data.max_level:
		return

	skill.exp += amount
	print("[技能] %s 获得 +%.1f 经验 (当前: %.1f / %.1f)" % [skill.data.display_name, amount, skill.exp, _get_required_exp(skill_id)])

	var old_total = get_total_level()

	var req_exp = _get_required_exp(skill_id)
	while skill.exp >= req_exp and skill.level < skill.data.max_level:
		skill.exp -= req_exp
		skill.level += 1
		print("[技能] %s 升到 %d 级了！" % [skill.data.display_name, skill.level])
		EventBus.skill_leveled_up.emit(skill_id, skill.level)
		req_exp = _get_required_exp(skill_id)

	var new_total = get_total_level()
	if new_total > old_total:
		print("[系统] 玩家总等级提升至：", new_total)


func _get_required_exp(skill_id: String) -> float:
	var skill = skills[skill_id]
	var base = skill.data.base_exp
	var mult = skill.data.exp_multiplier
	return base * pow(mult, skill.level - 1)
