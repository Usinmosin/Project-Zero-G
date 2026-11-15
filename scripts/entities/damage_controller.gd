class_name DamageController
extends Node

# 伤害后效果控制器：流血、燃烧，以及未来更多 DoT。
# 初始直伤仍由 HealthComponent 计算；这里只负责命中后的持续效果。
# 模块化：新效果只需在 _process 增加一个 tick 分支和 AmmoData 字段。

signal effect_applied(effect_id: String)

const TICK_INTERVAL := 0.5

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
	var bleed = effects.get("bleed", {})
	if typeof(bleed) == TYPE_DICTIONARY and not mechanical:
		if randf() <= float(bleed.get("chance", 0.0)):
			_add_effect("bleed", bleed, part_id)
	var burn = effects.get("burn", {})
	if typeof(burn) == TYPE_DICTIONARY:
		if randf() <= float(burn.get("chance", 0.0)):
			_add_effect("burn", burn, part_id)


func _add_effect(id: String, data: Dictionary, part_id: String) -> void:
	_effects[id] = {
		"damage_per_sec": float(data.get("damage", 1.0)),
		"remaining": float(data.get("duration", 3.0)),
		"part_id": part_id,
	}
	effect_applied.emit(id)


func has_effect(id: String) -> bool:
	return _effects.has(id)


func clear_effects() -> void:
	_effects.clear()


func _process(delta: float) -> void:
	if _health == null or _health.is_dead or _effects.is_empty():
		return
	_tick_timer += delta
	for id in _effects.keys():
		var e: Dictionary = _effects[id]
		e["remaining"] = float(e["remaining"]) - delta
		if float(e["remaining"]) <= 0.0:
			_effects.erase(id)
	if _tick_timer < TICK_INTERVAL:
		return
	_tick_timer -= TICK_INTERVAL
	for id in _effects.keys():
		var e: Dictionary = _effects[id]
		var part_id := str(e.get("part_id", "thorax"))
		var index := _health._part_from_id(part_id)
		if id == "bleed" and _health.is_part_mechanical(index):
			continue
		var tick_damage := float(e["damage_per_sec"]) * TICK_INTERVAL
		_health.take_damage(tick_damage, Vector3.ZERO, Vector3.ZERO, part_id, {})
