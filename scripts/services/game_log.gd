extends Node

# 全局事件日志：技能经验/升级等控制台输出同步到 Tab 日志页。

signal entry_added(text: String)

const MAX_ENTRIES := 120

var entries: Array[String] = []


func _ready() -> void:
	add_to_group("game_log")
	if not EventBus.skill_exp_gained.is_connected(_on_skill_exp):
		EventBus.skill_exp_gained.connect(_on_skill_exp)
	if not EventBus.skill_leveled_up.is_connected(_on_skill_level):
		EventBus.skill_leveled_up.connect(_on_skill_level)


func add(text: String) -> void:
	if text == "":
		return
	entries.append(text)
	if entries.size() > MAX_ENTRIES:
		entries.remove_at(0)
	entry_added.emit(text)


func _on_skill_exp(skill_id: String, amount: float) -> void:
	var data := ContentRegistry.get_skill(skill_id)
	var name := data.display_name if data != null else skill_id
	add("[技能] %s +%.1f 经验" % [name, amount])


func _on_skill_level(skill_id: String, new_level: int) -> void:
	var data := ContentRegistry.get_skill(skill_id)
	var name := data.display_name if data != null else skill_id
	add("[技能] %s 升到 %d 级" % [name, new_level])
