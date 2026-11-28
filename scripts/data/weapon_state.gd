extends Resource
class_name WeaponState

# 武器运行时状态，原型阶段只存弹匣内弹药
@export var magazine_ammo: int = 0
@export var current_durability: float = 1000.0   # 枪管耐久（旧字段名，存档兼容）
@export var action_durability: float = -1.0     # 枪机/枪栓耐久；-1 = 未初始化（按武器满值）
@export var part_durability: Dictionary = {}      # 槽id -> 部件剩余耐久；缺省 = 原装
@export var fire_mode: int = -1  # -1 = 未初始化，按武器 auto_fire 推导
@export var loaded_ammo_id: String = "" # 记录当前弹匣里装的是什么子弹
@export var preferred_ammo_id: String = "" # 下一次换弹选择的弹种
@export var tier: int = 0                  # 自制武器等级：0 = 未分级/制式，1~4 = T1~T4
@export var hotkey: int = -1             # 武器快捷键：0~9，-1 未绑定（10 键里的 0 用 0 表示）
@export var reload_stage: int = 0        # 两段式换弹：0 无 / 1 第一段 / 2 第二段
@export var reload_stage_remaining: float = 0.0  # 当前段剩余时间（切枪后保留）
@export var pending_reload_ammo_id: String = ""  # 换弹完成后要补的弹种（换弹中不扣备弹）
@export var pending_reload_amount: int = 0       # 换弹完成后要补的数量
@export var installed_attachments: Array[String] = []  # 已安装配件 id（每把枪独立）
@export var attachment_parents: Dictionary = {}        # child_id -> parent_id（转接口嵌套）
@export var custom_name: String = ""                   # 玩家自定义名；非空时优先显示


func to_dict() -> Dictionary:
	return {
		"magazine_ammo": magazine_ammo,
		"loaded_ammo_id": loaded_ammo_id,
		"preferred_ammo_id": preferred_ammo_id,
		"current_durability": current_durability,
		"action_durability": action_durability,
		"part_durability": part_durability.duplicate(true),
		"fire_mode": fire_mode,
		"tier": tier,
		"hotkey": hotkey,
		"reload_stage": reload_stage,
		"reload_stage_remaining": reload_stage_remaining,
		"pending_reload_ammo_id": pending_reload_ammo_id,
		"pending_reload_amount": pending_reload_amount,
		"installed_attachments": installed_attachments.duplicate(),
		"attachment_parents": attachment_parents.duplicate(true),
		"custom_name": custom_name,
	}


func from_dict(d: Dictionary) -> void:
	magazine_ammo = int(d.get("magazine_ammo", 0))
	loaded_ammo_id = str(d.get("loaded_ammo_id", ""))
	preferred_ammo_id = str(d.get("preferred_ammo_id", loaded_ammo_id))
	current_durability = float(d.get("current_durability", 1000.0))
	action_durability = float(d.get("action_durability", -1.0))
	var parts = d.get("part_durability", {})
	part_durability = parts.duplicate(true) if typeof(parts) == TYPE_DICTIONARY else {}
	fire_mode = int(d.get("fire_mode", -1))
	tier = int(d.get("tier", 0))
	hotkey = int(d.get("hotkey", -1))
	reload_stage = int(d.get("reload_stage", 0))
	reload_stage_remaining = float(d.get("reload_stage_remaining", 0.0))
	pending_reload_ammo_id = str(d.get("pending_reload_ammo_id", ""))
	pending_reload_amount = int(d.get("pending_reload_amount", 0))
	installed_attachments = _to_string_array(d.get("installed_attachments", []))
	var parents = d.get("attachment_parents", {})
	attachment_parents = parents.duplicate(true) if typeof(parents) == TYPE_DICTIONARY else {}
	custom_name = str(d.get("custom_name", ""))


# 枪机当前耐久；-1（旧档/未初始化）按满耐久
func action_current(wd: WeaponData) -> float:
	if wd == null or not wd.action_durability_enabled():
		return 0.0
	if action_durability < 0.0:
		return wd.action_max_durability
	return clampf(action_durability, 0.0, wd.action_max_durability)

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
