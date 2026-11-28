extends Node

# F1 调试面板技能等级控件验证。


func _ready() -> void:
	var panel := (load("res://scenes/ui/debug_panel.tscn") as PackedScene).instantiate()
	add_child(panel)
	await get_tree().process_frame
	print("[debug-skill] rows=", panel._skill_level_buttons.size())
	panel._apply_skill_level("pistol", 10, false)
	print("[debug-skill] pistol=", GameState.profile.skills.get("pistol", {}).get("level", -1))
	panel._set_all_skill_levels(4)
	print("[debug-skill] all4=", GameState.profile.skills.get("pistol", {}).get("level", -1),
		"/", GameState.profile.skills.get("melee", {}).get("level", -1))

	var player := (load("res://scenes/entities/player.tscn") as PackedScene).instantiate()
	add_child(player)
	await get_tree().process_frame
	panel._apply_skill_level("pistol", 9, false)
	var system := player.get_node("SkillSystem") as SkillSystem
	print("[debug-skill] system pistol=", system.get_skill_level("pistol"))
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0)
