class_name HealthBodyView
extends Control

# 塔科夫式人形生命图：头/胸/腹/四肢用颜色表示当前血量，黑肢用暗红。
# 这里只负责画人形；具体数值由 HUD 右侧的 7 行文字显示。

const PART_HEAD := 0
const PART_THORAX := 1
const PART_STOMACH := 2
const PART_LEFT_ARM := 3
const PART_RIGHT_ARM := 4
const PART_LEFT_LEG := 5
const PART_RIGHT_LEG := 6

const STROKE := Color(0.035, 0.045, 0.06, 0.95)

var _parts: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(108, 176)


func set_snapshot(parts: Array[Dictionary]) -> void:
	_parts = parts
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return

	var lookup: Dictionary = {}
	for part in _parts:
		lookup[int(part.get("part", -1))] = part

	# 腿
	_draw_part(PackedVector2Array([
		_p(0.40, 0.55), _p(0.49, 0.55), _p(0.47, 0.80), _p(0.44, 0.93),
		_p(0.36, 0.93), _p(0.38, 0.80),
	]), _color(lookup, PART_LEFT_LEG))
	_draw_part(PackedVector2Array([
		_p(0.51, 0.55), _p(0.60, 0.55), _p(0.62, 0.80), _p(0.64, 0.93),
		_p(0.56, 0.93), _p(0.53, 0.80),
	]), _color(lookup, PART_RIGHT_LEG))

	# 手臂
	_draw_part(PackedVector2Array([
		_p(0.38, 0.20), _p(0.30, 0.22), _p(0.25, 0.52), _p(0.28, 0.60),
		_p(0.34, 0.57), _p(0.38, 0.38),
	]), _color(lookup, PART_LEFT_ARM))
	_draw_part(PackedVector2Array([
		_p(0.62, 0.20), _p(0.70, 0.22), _p(0.75, 0.52), _p(0.72, 0.60),
		_p(0.66, 0.57), _p(0.62, 0.38),
	]), _color(lookup, PART_RIGHT_ARM))

	# 腹、胸、脖子
	_draw_part(PackedVector2Array([
		_p(0.40, 0.40), _p(0.60, 0.40), _p(0.58, 0.56), _p(0.42, 0.56),
	]), _color(lookup, PART_STOMACH))
	_draw_part(PackedVector2Array([
		_p(0.36, 0.18), _p(0.64, 0.18), _p(0.61, 0.41), _p(0.39, 0.41),
	]), _color(lookup, PART_THORAX))
	_draw_part(PackedVector2Array([
		_p(0.45, 0.14), _p(0.55, 0.14), _p(0.56, 0.19), _p(0.44, 0.19),
	]), _color(lookup, PART_THORAX))

	# 头
	var head_center := _p(0.5, 0.09)
	var head_radius := minf(size.x * 0.115, size.y * 0.065)
	var head_color := _color(lookup, PART_HEAD)
	draw_circle(head_center, head_radius, head_color)
	draw_arc(head_center, head_radius, 0.0, TAU, 32, STROKE, 1.5, true)

	# 黑肢加一道暗红斜线，远看也能认出来
	for part in _parts:
		if bool(part.get("blacked", false)):
			_draw_blacked_mark(int(part.get("part", -1)))


func _p(nx: float, ny: float) -> Vector2:
	return Vector2(nx * size.x, ny * size.y)


func _color(lookup: Dictionary, part_id: int) -> Color:
	var part: Dictionary = lookup.get(part_id, {})
	if part.is_empty():
		return Color(0.18, 0.2, 0.24, 0.45)
	var maximum := maxf(float(part.get("max", 1.0)), 1.0)
	var current := clampf(float(part.get("current", 0.0)), 0.0, maximum)
	var color := UiSkin.health_color(current / maximum, bool(part.get("blacked", false)))
	color.a = 0.9
	return color


func _draw_part(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, STROKE, 1.5, true)


func _draw_blacked_mark(part_id: int) -> void:
	var center := Vector2.ZERO
	var span := 0.0
	match part_id:
		PART_HEAD:
			center = _p(0.5, 0.09)
			span = minf(size.x * 0.05, size.y * 0.028)
		PART_THORAX:
			center = _p(0.5, 0.30)
			span = 7.0
		PART_STOMACH:
			center = _p(0.5, 0.48)
			span = 6.0
		PART_LEFT_ARM:
			center = _p(0.31, 0.40)
			span = 5.0
		PART_RIGHT_ARM:
			center = _p(0.69, 0.40)
			span = 5.0
		PART_LEFT_LEG:
			center = _p(0.42, 0.75)
			span = 5.0
		PART_RIGHT_LEG:
			center = _p(0.58, 0.75)
			span = 5.0
	if span <= 0.0:
		return
	var mark := Color(1.0, 0.3, 0.26, 0.85)
	draw_line(center + Vector2(-span, -span), center + Vector2(span, span), mark, 1.5, true)
	draw_line(center + Vector2(-span, span), center + Vector2(span, -span), mark, 1.5, true)
