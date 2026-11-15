extends Resource
class_name WeaponState

# 武器运行时状态，原型阶段只存弹匣内弹药
@export var magazine_ammo: int = 0
@export var current_durability: float = 100.0
@export var loaded_ammo_id: String = "" # 记录当前弹匣里装的是什么子弹
@export var preferred_ammo_id: String = "" # 下一次换弹选择的弹种
@export var hotkey: int = -1             # 武器快捷键：0~9，-1 未绑定（10 键里的 0 用 0 表示）
@export var reload_stage: int = 0        # 两段式换弹：0 无 / 1 第一段 / 2 第二段
@export var reload_stage_remaining: float = 0.0  # 当前段剩余时间（切枪后保留）
@export var installed_attachments: Array[String] = []  # 已安装配件 id（每把枪独立）
@export var attachment_parents: Dictionary = {}        # child_id -> parent_id（转接口嵌套）
@export var custom_name: String = ""                   # 玩家自定义名；非空时优先显示


func to_dict() -> Dictionary:
	return {
		"magazine_ammo": magazine_ammo,
		"loaded_ammo_id": loaded_ammo_id,
		"preferred_ammo_id": preferred_ammo_id,
		"current_durability": current_durability,
		"hotkey": hotkey,
		"reload_stage": reload_stage,
		"reload_stage_remaining": reload_stage_remaining,
		"installed_attachments": installed_attachments.duplicate(),
		"attachment_parents": attachment_parents.duplicate(true),
		"custom_name": custom_name,
	}


func from_dict(d: Dictionary) -> void:
	magazine_ammo = int(d.get("magazine_ammo", 0))
	loaded_ammo_id = str(d.get("loaded_ammo_id", ""))
	preferred_ammo_id = str(d.get("preferred_ammo_id", loaded_ammo_id))
	current_durability = float(d.get("current_durability", 100.0))
	hotkey = int(d.get("hotkey", -1))
	reload_stage = int(d.get("reload_stage", 0))
	reload_stage_remaining = float(d.get("reload_stage_remaining", 0.0))
	installed_attachments = _to_string_array(d.get("installed_attachments", []))
	var parents = d.get("attachment_parents", {})
	attachment_parents = parents.duplicate(true) if typeof(parents) == TYPE_DICTIONARY else {}
	custom_name = str(d.get("custom_name", ""))


func copy() -> WeaponState:
	var ws := WeaponState.new()
	ws.from_dict(to_dict())
	return ws


func _to_string_array(value) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for v in value:
			if v is String and v != "":
				out.append(v)
	return out
