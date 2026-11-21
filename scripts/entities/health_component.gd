class_name HealthComponent
extends Node

# 塔科夫式多部位生命组件。玩家和人形敌人共用。
# 7 个部位：头 / 胸 / 腹 / 左右手 / 左右腿。
# - 头或胸归零 = 死亡
# - 其他部位归零 = 黑肢；继续受伤会按比例转到胸部
# - 护甲按部位覆盖，来自 EquipmentComponent
# - 未来器官/义体/变异通过 BodyModifier 接口扩展，不改这里的部位定义

signal health_changed(current: float, maximum: float)
signal part_changed(part: int, current: float, maximum: float, blacked: bool)
signal damaged(raw_amount: float, applied_amount: float)
signal died()

enum BodyPart {
	HEAD = 0,
	THORAX = 1,
	STOMACH = 2,
	LEFT_ARM = 3,
	RIGHT_ARM = 4,
	LEFT_LEG = 5,
	RIGHT_LEG = 6,
}

const PART_IDS: Array[String] = [
	"head", "thorax", "stomach", "left_arm", "right_arm", "left_leg", "right_leg",
]
const PART_NAMES: Array[String] = [
	"头", "胸", "腹", "左手", "右手", "左腿", "右腿",
]
# 默认比例，总和 1.0；最终按 max_health 缩放
const DEFAULT_RATIOS: Array[float] = [0.20, 0.35, 0.15, 0.075, 0.075, 0.075, 0.075]

@export var max_health: float = 100.0
@export var armor_provider_path: NodePath = ^"../EquipmentComponent"

@export_group("护甲")
@export var armor_softness: float = 50.0
@export var max_armor_reduction: float = 0.75

@export_group("部位命中")
@export var use_hit_zones: bool = true
@export var head_height: float = 1.45
@export var leg_height: float = 0.62
@export var stomach_height: float = 1.0
@export var arm_width: float = 0.28
@export var head_multiplier: float = 2.0
@export var arm_multiplier: float = 0.8
@export var leg_multiplier: float = 0.75
@export var blacked_damage_transfer: float = 0.5

@export_group("扩展")
# 预留：未来器官/义体/变异可以按部位添加最大生命/减伤修正
@export var part_health_bonus: Dictionary = {}   # {"head": 10.0, ...}
@export var part_damage_multiplier: Dictionary = {} # {"thorax": 0.9, ...}
@export var body_modifiers: Array[BodyModifierData] = [] # 器官/义体/变异接口

var parts: Dictionary = {} # BodyPart -> {health, max, blacked}
var part_types: Dictionary = {} # BodyPart -> "biological"/"mechanical"
var current_health: float = 0.0
var is_dead: bool = false
var _death_emitted: bool = false
var _limb_cache_key: int = -1
var _limb_cache: Dictionary = {}
var _base_max_health: float = 100.0

var _armor_provider: EquipmentComponent = null


func _ready() -> void:
	_base_max_health = max_health
	_rebuild_parts()
	_armor_provider = get_node_or_null(armor_provider_path) as EquipmentComponent
	if _armor_provider == null:
		_armor_provider = get_parent().get_node_or_null("EquipmentComponent") as EquipmentComponent


func _rebuild_parts() -> void:
	var ratio_sum := 0.0
	for r in DEFAULT_RATIOS:
		ratio_sum += r
	parts.clear()
	var total_max := 0.0
	for i in range(DEFAULT_RATIOS.size()):
		var base_max: float = _base_max_health * DEFAULT_RATIOS[i] / maxf(ratio_sum, 0.001)
		var bonus := float(part_health_bonus.get(PART_IDS[i], 0.0))
		for mod in body_modifiers:
			if mod != null and (mod.part_id == "" or mod.part_id == PART_IDS[i]):
				bonus += mod.health_bonus
		var part_max := maxf(base_max + bonus, 1.0)
		parts[i] = {"health": part_max, "max": part_max, "blacked": false}
		total_max += part_max
	_apply_part_types()
	max_health = total_max
	current_health = total_max
	is_dead = false
	_death_emitted = false


# 敌人/不同体型用：按总生命重建部位
func configure_max_health(total: float) -> void:
	_base_max_health = maxf(total, 1.0)
	max_health = _base_max_health
	_rebuild_parts()
	_emit_all()


# 非人形敌人：只保留少数部位，比例按体型重排（传 7 个，未用部位传 0）
func set_part_ratios(ratios: Array[float]) -> void:
	var total := maxf(max_health, 1.0)
	parts.clear()
	var sum := 0.0
	for i in range(PART_IDS.size()):
		var ratio := clampf(ratios[i] if i < ratios.size() else 0.0, 0.0, 1.0)
		var pmax := total * ratio
		parts[i] = {"health": pmax, "max": pmax, "blacked": pmax <= 0.0}
		sum += pmax
	max_health = maxf(sum, 1.0)
	_base_max_health = max_health
	current_health = get_total_health()
	is_dead = false
	_death_emitted = false
	_apply_part_types()
	_emit_all()


# 整具身体统一材质类型：生物 / 机械
func set_all_part_types(type: String) -> void:
	for i in range(PART_IDS.size()):
		part_types[i] = type


func _apply_part_types() -> void:
	part_types.clear()
	for i in range(PART_IDS.size()):
		part_types[i] = "biological"
	for mod in body_modifiers:
		if mod == null or not mod.replace_limb or mod.part_id == "":
			continue
		var index := PART_IDS.find(mod.part_id)
		if index >= 0:
			part_types[index] = "mechanical" if mod.limb_type == BodyModifierData.LimbType.MECHANICAL else "biological"


func get_part_type(part: int) -> String:
	return str(part_types.get(part, "biological"))


func is_part_mechanical(part: int) -> bool:
	return get_part_type(part) == "mechanical"


func get_status_resistance(effect_id: String) -> float:
	var best := 0.0
	for mod in body_modifiers:
		if mod != null:
			best = maxf(best, mod.resistance_for(effect_id))
	if _armor_provider == null:
		_armor_provider = get_node_or_null(armor_provider_path) as EquipmentComponent
	if _armor_provider != null and _armor_provider.has_method("get_status_resistance"):
		best = maxf(best, float(_armor_provider.get_status_resistance(effect_id)))
	return clampf(best, 0.0, 1.0)


func reset() -> void:
	_rebuild_parts()
	_emit_all()


# 安装/卸下身体改造后重算部位上限，尽量保持当前血量比例和黑肢状态
func export_blacked_parts() -> Array[String]:
	var out: Array[String] = []
	for i in range(parts.size()):
		if bool(parts[i]["blacked"]):
			out.append(PART_IDS[i])
	return out


func apply_blacked_parts(part_ids: Array[String]) -> void:
	if is_dead:
		return
	for id in part_ids:
		var index := PART_IDS.find(id)
		if index < 0 or not parts.has(index):
			continue
		parts[index]["health"] = 0.0
		parts[index]["blacked"] = true
	current_health = get_total_health()
	_emit_all()


func apply_body_modifiers(mods: Array[BodyModifierData]) -> void:
	if is_dead:
		return
	var ratio := current_health / maxf(max_health, 0.001)
	var blacked: Dictionary = {}
	for i in range(parts.size()):
		blacked[i] = bool(parts[i]["blacked"])
	body_modifiers = mods
	_rebuild_parts()
	for i in range(parts.size()):
		var p: Dictionary = parts[i]
		p["blacked"] = bool(blacked.get(i, false))
		p["health"] = float(p["max"]) * clampf(ratio, 0.0, 1.0) if not p["blacked"] else 0.0
	current_health = get_total_health()
	_emit_all()


func set_current_health(value: float) -> void:
	# 测试/读档/调试用：按比例分配到各部位
	var ratio := clampf(value / maxf(max_health, 0.001), 0.0, 1.0)
	for i in range(parts.size()):
		var p: Dictionary = parts[i]
		p["health"] = p["max"] * ratio
		p["blacked"] = false
	current_health = get_total_health()
	is_dead = false
	_death_emitted = false
	_emit_all()


func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, _hit_direction: Vector3 = Vector3.ZERO, part_id: String = "", damage_profile: Dictionary = {}) -> float:
	if is_dead or amount <= 0.0:
		return 0.0

	var before := get_total_health()
	var part := _part_from_id(part_id) if part_id != "" else _hit_part(hit_position)
	var zone_mult: float = _part_multiplier(part)
	var type_key := "mechanical" if is_part_mechanical(part) else "biological"
	var type_mult := float(damage_profile.get(type_key, 1.0))
	var armor_damage_mult := float(damage_profile.get("armor", 1.0))
	var armor := get_armor_value(part)
	var reduction := 0.0
	if armor > 0.0:
		reduction = minf(armor / (armor + maxf(armor_softness, 1.0)), max_armor_reduction)
	var applied := amount * zone_mult * type_mult * (1.0 - reduction)
	_damage_part(part, applied)
	if armor > 0.0 and _armor_provider != null and _armor_provider.has_method("damage_armor_for_part"):
		_armor_provider.damage_armor_for_part(PART_IDS[part], amount * armor_damage_mult)

	current_health = get_total_health()
	damaged.emit(amount, before - current_health)
	health_changed.emit(current_health, max_health)
	if is_dead or current_health <= 0.0:
		_die()
	return before - current_health


func _part_from_id(part_id: String) -> int:
	var index := PART_IDS.find(part_id)
	return index if index >= 0 else BodyPart.THORAX


func _damage_part(part: int, amount: float, allow_transfer: bool = true) -> void:
	if amount <= 0.0 or not parts.has(part):
		return
	var p: Dictionary = parts[part]
	if p["blacked"]:
		# 黑肢继续受伤：部分转到胸部
		if allow_transfer and part != BodyPart.THORAX:
			_damage_part(BodyPart.THORAX, amount * blacked_damage_transfer, false)
		return

	var health: float = float(p["health"]) - amount
	var overflow := 0.0
	if health <= 0.0:
		overflow = -health
		health = 0.0
		p["blacked"] = true
	p["health"] = health
	part_changed.emit(part, health, float(p["max"]), bool(p["blacked"]))

	if health <= 0.0 and part in [BodyPart.HEAD, BodyPart.THORAX]:
		is_dead = true
		return
	if overflow > 0.0 and allow_transfer and part not in [BodyPart.HEAD, BodyPart.THORAX]:
		_damage_part(BodyPart.THORAX, overflow * blacked_damage_transfer, false)


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var remaining := amount
	# 优先治疗胸/头，再其他部位；黑肢不会自动恢复
	for part in [BodyPart.THORAX, BodyPart.HEAD, BodyPart.STOMACH, BodyPart.LEFT_ARM, BodyPart.RIGHT_ARM, BodyPart.LEFT_LEG, BodyPart.RIGHT_LEG]:
		if remaining <= 0.0:
			break
		var p: Dictionary = parts[part]
		if p["blacked"]:
			continue
		var missing: float = float(p["max"]) - float(p["health"])
		if missing <= 0.0:
			continue
		var add := minf(missing, remaining)
		p["health"] = float(p["health"]) + add
		remaining -= add
		part_changed.emit(part, p["health"], p["max"], false)
	current_health = get_total_health()
	health_changed.emit(current_health, max_health)


func heal_part(part: int, amount: float) -> void:
	if is_dead or amount <= 0.0 or not parts.has(part):
		return
	var p: Dictionary = parts[part]
	if p["blacked"]:
		return
	p["health"] = minf(float(p["health"]) + amount, float(p["max"]))
	part_changed.emit(part, p["health"], p["max"], false)
	current_health = get_total_health()
	health_changed.emit(current_health, max_health)


func get_total_health() -> float:
	var total := 0.0
	for i in range(parts.size()):
		var p: Dictionary = parts[i]
		if not p["blacked"]:
			total += float(p["health"])
	return total


func get_part_health(part: int) -> float:
	if not parts.has(part):
		return 0.0
	return float(parts[part]["health"])


func get_part_max(part: int) -> float:
	if not parts.has(part):
		return 0.0
	return float(parts[part]["max"])


func is_part_blacked(part: int) -> bool:
	return parts.has(part) and bool(parts[part]["blacked"])


func has_blacked_part() -> bool:
	for i in range(parts.size()):
		if bool(parts[i]["blacked"]):
			return true
	return false


# 黑肢惩罚：移动/跳跃/散布/换弹/后坐
func get_limb_penalties() -> Dictionary:
	var black_legs := 0
	var black_arms := 0
	if is_part_blacked(BodyPart.LEFT_LEG):
		black_legs += 1
	if is_part_blacked(BodyPart.RIGHT_LEG):
		black_legs += 1
	if is_part_blacked(BodyPart.LEFT_ARM):
		black_arms += 1
	if is_part_blacked(BodyPart.RIGHT_ARM):
		black_arms += 1
	# 黑肢状态不变时直接复用上次结果，避免开火/移动热路径每帧 new Dictionary
	var cache_key := black_legs * 10 + black_arms
	if cache_key == _limb_cache_key and not _limb_cache.is_empty():
		return _limb_cache
	_limb_cache_key = cache_key

	var move := 1.0
	var jump := 1.0
	if black_legs == 1:
		move = 0.65
		jump = 0.8
	elif black_legs >= 2:
		move = 0.4
		jump = 0.5

	var spread := 1.0
	var reload := 1.0
	var recoil := 1.0
	if black_arms == 1:
		spread = 1.35
		reload = 1.25
		recoil = 1.15
	elif black_arms >= 2:
		spread = 1.8
		reload = 1.6
		recoil = 1.35

	for mod in body_modifiers:
		if mod != null and mod.replace_limb:
			move *= mod.limb_speed_multiplier
			jump *= mod.limb_jump_multiplier

	var result := {
		"move_speed": move,
		"jump": jump,
		"spread": spread,
		"reload": reload,
		"recoil": recoil,
	}
	_limb_cache = result
	return result


# 手术：恢复一个黑肢到最大生命的 ratio 比例
func restore_blacked_part(ratio: float = 0.35) -> bool:
	if is_dead:
		return false
	for part in [BodyPart.STOMACH, BodyPart.LEFT_ARM, BodyPart.RIGHT_ARM, BodyPart.LEFT_LEG, BodyPart.RIGHT_LEG]:
		if not is_part_blacked(part):
			continue
		var p: Dictionary = parts[part]
		p["blacked"] = false
		p["health"] = float(p["max"]) * clampf(ratio, 0.05, 1.0)
		current_health = get_total_health()
		part_changed.emit(part, p["health"], p["max"], false)
		health_changed.emit(current_health, max_health)
		return true
	return false


func get_armor_value(part: int = -1) -> float:
	if _armor_provider == null:
		_armor_provider = get_node_or_null(armor_provider_path) as EquipmentComponent
	if _armor_provider == null:
		return 0.0
	if part >= 0:
		return _armor_provider.get_armor_for_part(PART_IDS[part])
	# 旧接口：全部护甲值总和（UI/测试用）
	var total := 0.0
	for stack in _armor_provider.get_equipped_stacks():
		var gear := stack.item as GearData
		if gear != null:
			total += gear.armor_value
	return total


func get_armor_reduction(part: int = -1) -> float:
	var armor := get_armor_value(part)
	if armor <= 0.0:
		return 0.0
	return minf(armor / (armor + maxf(armor_softness, 1.0)), max_armor_reduction)


func get_parts_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(PART_IDS.size()):
		var p: Dictionary = parts.get(i, {"health": 0.0, "max": 1.0, "blacked": true})
		out.append({
			"part": i,
			"id": PART_IDS[i],
			"name": PART_NAMES[i],
			"current": float(p["health"]),
			"max": float(p["max"]),
			"blacked": bool(p["blacked"]),
		})
	return out


func _hit_part(hit_position: Vector3) -> int:
	if not use_hit_zones or hit_position == Vector3.ZERO:
		return BodyPart.THORAX
	var body := get_parent() as Node3D
	if body == null:
		return BodyPart.THORAX
	var local := body.to_local(hit_position)
	if local.y >= head_height:
		return BodyPart.HEAD
	if local.y <= leg_height:
		return BodyPart.LEFT_LEG if local.x < 0.0 else BodyPart.RIGHT_LEG
	if absf(local.x) >= arm_width:
		return BodyPart.LEFT_ARM if local.x < 0.0 else BodyPart.RIGHT_ARM
	if local.y <= stomach_height:
		return BodyPart.STOMACH
	return BodyPart.THORAX


func _part_multiplier(part: int) -> float:
	var base := 1.0
	match part:
		BodyPart.HEAD:
			base = head_multiplier
		BodyPart.LEFT_ARM, BodyPart.RIGHT_ARM:
			base = arm_multiplier
		BodyPart.LEFT_LEG, BodyPart.RIGHT_LEG:
			base = leg_multiplier
	var extra := float(part_damage_multiplier.get(PART_IDS[part], 1.0))
	for mod in body_modifiers:
		if mod != null and (mod.part_id == "" or mod.part_id == PART_IDS[part]):
			extra *= mod.damage_multiplier
	return base * extra


func _die() -> void:
	if _death_emitted:
		return
	is_dead = true
	_death_emitted = true
	died.emit()


func _emit_all() -> void:
	current_health = get_total_health()
	health_changed.emit(current_health, max_health)
	for i in range(parts.size()):
		var p: Dictionary = parts[i]
		part_changed.emit(i, float(p["health"]), float(p["max"]), bool(p["blacked"]))
