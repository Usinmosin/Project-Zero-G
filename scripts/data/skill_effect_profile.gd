class_name SkillEffectProfile
extends Resource

# 一条属性曲线：Lv1（重惩罚）→ Lv4（基线）→ Lv10（专精）。
# 用 Dictionary 而不是每级一张资源，调数值只需要改数组。

@export var curves: Array[Dictionary] = []


func get_curve(stat_id: String) -> Dictionary:
	for curve in curves:
		if str(curve.get("stat_id", "")) == stat_id:
			return curve
	return {}


func value_at(stat_id: String, level: int) -> float:
	var curve := get_curve(stat_id)
	if curve.is_empty():
		return 1.0
	return _value_from_curve(curve, level)


func values_at(level: int) -> Dictionary:
	var out := {}
	for curve in curves:
		out[str(curve.get("stat_id", ""))] = _value_from_curve(curve, level)
	return out


func _value_from_curve(curve: Dictionary, level: int) -> float:
	var lv := clampi(level, 1, 10)
	if curve.has("values"):
		var values: Array = curve["values"]
		if values.size() >= 10:
			return float(values[lv - 1])
	var at_one := float(curve.get("level_1", 1.0))
	var baseline_level := int(curve.get("baseline_level", 4))
	var baseline := float(curve.get("baseline", 1.0))
	var at_max := float(curve.get("level_10", 1.0))
	if lv <= baseline_level:
		var span := maxf(float(baseline_level - 1), 1.0)
		var t := float(lv - 1) / span
		return lerpf(at_one, baseline, t)
	var span2 := maxf(float(10 - baseline_level), 1.0)
	var t2 := float(lv - baseline_level) / span2
	return lerpf(baseline, at_max, t2)
