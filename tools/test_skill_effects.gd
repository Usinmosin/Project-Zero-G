extends Node

# 技能曲线/多技能叠加的最小验证。


func _ready() -> void:
	_run()


func _run() -> void:
	var profile := load("res://data/skills/profiles/weapon_handling.tres") as SkillEffectProfile
	print("[skill] profile=", profile != null)
	if profile != null:
		for lv in [1, 2, 3, 4, 7, 10]:
			print("[skill] Lv", lv, " recoil=", profile.value_at("recoil", lv),
				" spread=", profile.value_at("spread", lv),
				" ads=", profile.value_at("ads_speed", lv))
	var pistol := ContentRegistry.get_skill("pistol")
	print("[skill] pistol=", pistol != null, " profile=", pistol.effect_profile != null if pistol != null else false)
	if pistol != null:
		var stack := WeaponState.new()
		var system := SkillSystem.new()
		system.skills = {
			"pistol": {"level": 7, "data": pistol},
			"shooting": {"level": 4, "data": ContentRegistry.get_skill("shooting")},
			"reloading": {"level": 4, "data": ContentRegistry.get_skill("reloading")},
		}
		var weapon := load("res://data/weapons/pistol.tres") as WeaponData
		var mods := SkillEffectService.weapon_modifiers(weapon, stack, system)
		print("[skill] totals=", mods["totals"])
		print("[skill] breakdown=", mods["breakdown"].size())

		# 多技能：手枪 + 连发组件（改装授予 smg 标签）
		var modded := WeaponState.new()
		modded.installed_attachments = ["pistol_full_auto"]
		system.skills["smg"] = {"level": 1, "data": ContentRegistry.get_skill("smg")}
		var multi := SkillEffectService.weapon_modifiers(weapon, modded, system)
		print("[skill] multi totals=", multi["totals"])
		print("[skill] multi skills=", multi["breakdown"].map(func(x): return "%s Lv%d x%.1f" % [x["skill_id"], x["level"], x["weight"]]))

		var melee := load("res://data/weapons/melee_sanleng.tres") as WeaponData
		system.skills["melee"] = {"level": 1, "data": ContentRegistry.get_skill("melee")}
		var mm := SkillEffectService.weapon_modifiers(melee, WeaponState.new(), system)
		print("[skill] melee totals=", mm["totals"], " breakdown=", mm["breakdown"].size())
	get_tree().quit(0)
