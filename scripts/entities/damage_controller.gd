class_name DamageController
extends Node

# 伤害后效果控制器：流血、燃烧，以及未来更多 DoT。
# 初始直伤仍由 HealthComponent 计算；这里只负责命中后的持续效果。
# 模块化：新效果只需在 _process 增加一个 tick 分支和 AmmoData 字段。

signal effect_applied(effect_id: String)
signal effects_changed

const TICK_INTERVAL := 0.5
const BIOLOGICAL_EFFECTS := ["bleed", "poison", "burn"]
const MECHANICAL_EFFECTS := ["emp"]

var _health: HealthComponent = null
var _effects: Dictionary = {} # id -> {damage_per_sec, remaining, part_id}
var _tick_timer: float = 0.0


func _ready() -> void:
	_health = get_parent().get_node_or_null("HealthComponent") as HealthComponent
	if _health == null:
		_health = get_parent().get_node_or_null("HealthComp") as HealthComponent


func apply_from_profile(profile: Dictionary, part_id: String) -> void:
	if _health == null or profile.is_empty():
		return
	var effects = profile.get("effects", {})
	if typeof(effects) != TYPE_DICTIONARY:
		return
	var mechanical := _health.is_part_mechanical(_health._part_from_id(part_id)) if part_id != "" else false
	for id in ["bleed", "burn", "poison", "emp"]:
		var data = effects.get(id, {})
		if typeof(data) != TYPE_DICTIONARY:
			continue
		if id in BIOLOGICAL_EFFECTS and mechanical:
			continue
		if id in MECHANICAL_EFFECTS and not mechanical:
			continue
		var chance := float(data.get("chance", 0.0)) * (1.0 - _health.get_status_resistance(id))
		if randf() <= chance:
			_add_effect(id, data, part_id)


func _add_effect(id: String, data: Dictionary, part_id: String) -> void:
	_effects[id] = {
		"damage_per_sec": float(data.get("damage", 1.0)),
		"remaining": float(data.get("duration", 3.0)),
		"duration": float(data.get("duration", 3.0)),
		"part_id": part_id,
	}
	effect_applied.emit(id)
	effects_changed.emit()


func has_effect(id: String) -> bool:
	return _effects.has(id)


func clear_effect(id: String) -> void:
	if _effects.erase(id):
		effects_changed.emit()


func clear_effects() -> void:
	if _effects.is_empty():
		return
	_effects.clear()
	effects_changed.emit()


func get_effects_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _effects:
		var e: Dictionary = _effects[id]
		out.append({
			"id": id,
			"remaining": float(e["remaining"]),
			"duration": float(e.get("duration", e["remaining"])),
			"damage_per_sec": float(e["damage_per_sec"]),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary): return str(a["id"]) < str(b["id"]))
	return out


func _process(delta: float) -> void:
	if _health == null or _health.is_dead or _effects.is_empty():
		return
	_tick_timer += delta
	for id in _effects.keys():
		var e: Dictionary = _effects[id]
		e["remaining"] = float(e["remaining"]) - delta
		if float(e["remaining"]) <= 0.0:
			_effects.erase(id)
			effects_changed.emit()
	if _tick_timer < TICK_INTERVAL:
		return
	_tick_timer -= TICK_INTERVAL
	for id in _effects.keys():
		var e: Dictionary = _effects[id]
		var part_id := str(e.get("part_id", "thorax"))
		var index := _health._part_from_id(part_id)
		if id in BIOLOGICAL_EFFECTS and _health.is_part_mechanical(index):
			continue
		if id in MECHANICAL_EFFECTS and not _health.is_part_mechanical(index):
			continue
		var tick_damage := float(e["damage_per_sec"]) * TICK_INTERVAL
		_health.take_damage(tick_damage, Vector3.ZERO, Vector3.ZERO, part_id, {})
