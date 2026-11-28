class_name WeaponSway
extends Node

# ==================== 2D 武器手感组件 ====================
# 挂在 HUD/WeaponView 下，控制 WeaponSprite 的 position / rotation，提供：
#   1. 移动摆动 bob：走路时枪左右摇 + 上下起伏，幅度随速度变化
#   2. 视角晃动 look sway：转视角时枪往反方向拖一下，停下来回正
#   3. 待机呼吸 idle：站着不动时轻微上下浮动
#   4. 视觉后坐 recoil kick：开火时枪往上一顶，然后回正（数值来自武器 .tres）
# 只影响表现，不影响子弹方向与命中，参数随便调都不会改变打法平衡。

@export_group("目标")
@export var target_path: NodePath = ^"../WeaponSprite"
@export var sway_enabled: bool = true

@export_group("移动摆动")
@export var bob_enabled: bool = true
@export var bob_amount: Vector2 = Vector2(8.0, 5.0)      # 最大水平 / 垂直摆幅（像素）
@export var bob_frequency: float = 10.0                  # 步频，越大抖得越快
@export var bob_speed_reference: float = 5.0             # 达到最大摆幅对应的移动速度（m/s）
@export var bob_smoothing: float = 8.0                   # 起步 / 停下的过渡速度

@export_group("视角晃动")
@export var look_sway_enabled: bool = true
@export var look_sway_amount: Vector2 = Vector2(0.45, 0.35)  # 每 1 像素鼠标位移 -> 武器偏移像素
@export var look_sway_max: Vector2 = Vector2(26.0, 18.0)     # 偏移上限（像素）
@export var look_sway_smoothing: float = 9.0                  # 回正速度
@export var look_sway_rotation_deg: float = 1.5               # 最大倾斜角度（度）

@export_group("待机呼吸")
@export var idle_enabled: bool = true
@export var idle_amount: float = 2.0                      # 上下浮动像素
@export var idle_frequency: float = 1.5                   # 呼吸频率

@export_group("视觉后坐")
@export var recoil_recovery: float = 12.0                 # 视觉后坐回正速度
@export var recoil_rotation_amount: float = 0.12          # 每像素后坐带来的随机倾斜（度）

@export_group("瞄准")
@export var aim_offset: Vector2 = Vector2(-70.0, -18.0)   # 瞄准时枪位偏移（像素，往屏幕中间/上方靠）
@export var aim_offset_smoothing: float = 12.0            # 收枪/放枪过渡速度
@export_range(0.0, 1.0, 0.05) var aim_sway_scale: float = 0.45  # 瞄准时摆动/后坐衰减

var _target: Node2D = null
var _base_position := Vector2.ZERO
var _bob_time := 0.0
var _move_blend := 0.0
var _look_delta := Vector2.ZERO
var _sway_offset := Vector2.ZERO
var _recoil_offset := Vector2.ZERO
var _recoil_rotation := 0.0
var _idle_time := 0.0
var _player: Node = null
var _handling_scale: float = 1.0
var _skill_sway: float = 1.0
var _aiming: bool = false
var _aim_offset_current := Vector2.ZERO


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node2D
	if _target == null:
		push_warning("WeaponSway: 找不到目标 %s" % target_path)
		return
	_base_position = _target.position


# 由 WeaponController 在切枪时调用：人机功效越高，摆动越小
func set_ergonomics(value: float, skill_sway: float = 1.0) -> void:
	var t := clampf(value / 100.0, 0.0, 1.0)
	_skill_sway = maxf(skill_sway, 0.05)
	_handling_scale = lerpf(1.3, 0.8, t) * _skill_sway


# 瞄准：枪往中间收，同时压住摆动/后坐
func set_aiming(active: bool) -> void:
	_aiming = active


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_delta += (event as InputEventMouseMotion).relative


func _process(delta: float) -> void:
	if _target == null:
		return

	# ---------- 移动摆动 ----------
	var player := _get_player()
	var move_intensity := 0.0
	if player != null:
		var v: Vector3 = player.velocity
		var hspeed := Vector2(v.x, v.z).length()
		move_intensity = clampf(hspeed / maxf(bob_speed_reference, 0.01), 0.0, 1.0)
	_move_blend = lerpf(_move_blend, move_intensity, 1.0 - exp(-bob_smoothing * delta))

	var bob := Vector2.ZERO
	if sway_enabled and bob_enabled and _move_blend > 0.001:
		_bob_time += delta * bob_frequency * (0.6 + _move_blend * 0.8)
		bob.x = sin(_bob_time) * bob_amount.x * _move_blend * _handling_scale
		# 垂直用两倍频的绝对值：像脚步一样一下一下往下沉
		bob.y = -absf(sin(_bob_time * 2.0)) * bob_amount.y * _move_blend * _handling_scale

	# ---------- 待机呼吸 ----------
	var idle := Vector2.ZERO
	if sway_enabled and idle_enabled and _move_blend < 0.2:
		_idle_time += delta * idle_frequency
		idle.y = sin(_idle_time) * idle_amount * (1.0 - _move_blend / 0.2)

	# ---------- 视角晃动 ----------
	var sway_target := Vector2.ZERO
	if sway_enabled and look_sway_enabled:
		sway_target = -_look_delta * look_sway_amount * _handling_scale
		sway_target.x = clampf(sway_target.x, -look_sway_max.x, look_sway_max.x)
		sway_target.y = clampf(sway_target.y, -look_sway_max.y, look_sway_max.y)
	_sway_offset = _sway_offset.lerp(sway_target, 1.0 - exp(-look_sway_smoothing * delta))
	_look_delta = Vector2.ZERO

	# ---------- 视觉后坐回正 ----------
	var recover := 1.0 - exp(-recoil_recovery * delta)
	_recoil_offset = _recoil_offset.lerp(Vector2.ZERO, recover)
	_recoil_rotation = lerpf(_recoil_rotation, 0.0, recover)

	# ---------- 瞄准收枪 ----------
	var aim_target := aim_offset if _aiming else Vector2.ZERO
	_aim_offset_current = _aim_offset_current.lerp(aim_target, 1.0 - exp(-aim_offset_smoothing * delta))
	var swing_scale := aim_sway_scale if _aiming else 1.0

	# ---------- 应用 ----------
	_target.position = _base_position + (bob + idle + _sway_offset + _recoil_offset) * swing_scale + _aim_offset_current
	var sway_rotation := 0.0
	if look_sway_max.x > 0.0:
		sway_rotation = (_sway_offset.x / look_sway_max.x) * look_sway_rotation_deg
	_target.rotation = deg_to_rad((sway_rotation + _recoil_rotation) * swing_scale)


# 开火时由 WeaponView.kick_recoil() 调用：枪往上顶一下 + 一点随机倾斜
func add_recoil_kick(amount: float) -> void:
	if amount <= 0.0:
		return
	_recoil_offset.y -= amount
	_recoil_rotation += randf_range(-1.0, 1.0) * amount * recoil_rotation_amount


func _get_player() -> Node:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player")
	return _player
