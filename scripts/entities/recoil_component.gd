class_name RecoilComponent
extends Node

# ==================== 后坐力组件（相机部分）====================
# 由 WeaponController 在每发开火后调用 apply_recoil(weapon)。
# 只负责“视角上的后坐”：Head 的俯仰（枪口上抬）+ Player 的少量左右偏转，
# 以及每帧把视角缓慢回正。每把枪的后坐力数值写在 WeaponData 的 .tres 里。
#
# 视觉上的 2D 武器后坐由 WeaponSway.add_recoil_kick() 负责，两者互不干扰。

@export var head_path: NodePath = ^"../Head"
@export var player_path: NodePath = ^".."
@export var enabled: bool = true
@export var pitch_min_deg: float = -88.0   # 和 player.gd 的 ±89° 限制留 1° 余量
@export var pitch_max_deg: float = 88.0

var _head: Node3D = null
var _player: Node3D = null
var _pitch_debt: float = 0.0    # 还需要回正的俯仰（度，正 = 已上抬）
var _yaw_debt: float = 0.0      # 还需要回正的偏转（度）
var _recovery: float = 9.0      # 回正速度，由最近一次开火的武器决定


func _ready() -> void:
	add_to_group("recoil_component")
	_head = get_node_or_null(head_path) as Node3D
	_player = get_node_or_null(player_path) as Node3D
	if _head == null or _player == null:
		push_warning("RecoilComponent: head/player 路径不正确，后坐力不会生效")


# 一次开火调用（兼容旧调用）：直接读武器原始数据
func apply_recoil(weapon: WeaponData) -> void:
	if weapon == null:
		return
	apply_recoil_stats(
		weapon.recoil_pitch,
		weapon.recoil_yaw,
		weapon.recoil_max_pitch,
		weapon.recoil_recovery,
		weapon.ergonomics,
	)


# 一次开火调用：传入已经过配件修正的值
func apply_recoil_stats(pitch_base: float, yaw_base: float, max_pitch: float, recovery: float, ergonomics: float) -> void:
	if not enabled or _head == null or _player == null:
		return

	# 每发加一点随机，避免弹道完全可预测
	var ergo := clampf(ergonomics, 0.0, 100.0) / 100.0
	var handling := lerpf(1.15, 0.85, ergo)
	var pitch := maxf(pitch_base, 0.0) * handling * randf_range(0.85, 1.15)
	var yaw := randf_range(-1.0, 1.0) * maxf(yaw_base, 0.0) * handling

	# 连续射击累计上抬有上限：到顶后只保留左右抖动
	if _pitch_debt + pitch > max_pitch:
		pitch = maxf(max_pitch - _pitch_debt, 0.0)

	# 人机功效越高，回正越快
	_recovery = maxf(recovery * lerpf(0.75, 1.35, ergo), 0.1)

	if pitch > 0.0:
		var before := _head.rotation.x
		_head.rotation.x = clampf(
			before + deg_to_rad(pitch),
			deg_to_rad(pitch_min_deg),
			deg_to_rad(pitch_max_deg)
		)
		# 只记录“真正应用了多少”，被上下限截断的部分不算，避免之后莫名往下拽
		_pitch_debt += rad_to_deg(_head.rotation.x - before)

	# 左右后坐：正负随机。玩家自己转鼠标的输入不受影响
	_player.rotation.y -= deg_to_rad(yaw)
	_yaw_debt += yaw


# 每帧回正：按比例衰减，离目标越近回得越慢，手感自然
func _process(delta: float) -> void:
	if _head == null or _player == null:
		return
	if _pitch_debt <= 0.001 and absf(_yaw_debt) <= 0.001:
		return

	var step := 1.0 - exp(-_recovery * delta)

	var recover_pitch := _pitch_debt * step
	_head.rotation.x = clampf(
		_head.rotation.x - deg_to_rad(recover_pitch),
		deg_to_rad(pitch_min_deg),
		deg_to_rad(pitch_max_deg)
	)
	_pitch_debt = maxf(_pitch_debt - recover_pitch, 0.0)

	var recover_yaw := _yaw_debt * step
	_player.rotation.y += deg_to_rad(recover_yaw)
	_yaw_debt -= recover_yaw


# 传送、重生、读档后清空未回正的后坐
func reset_recoil() -> void:
	_pitch_debt = 0.0
	_yaw_debt = 0.0
