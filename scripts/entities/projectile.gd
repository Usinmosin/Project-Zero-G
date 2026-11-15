class_name Projectile
extends CharacterBody3D

# ==================== 核心状态变量 ====================
# 记录当前帧子弹的真实飞行速度向量（包含方向、速度和受重力影响后的下坠）
var _velocity: Vector3 = Vector3.ZERO

# 记录子弹刚发射时的初始朝向（主要用于命中时把方向传给敌人做击退或流血判定）
var _direction: Vector3 = Vector3.FORWARD

# 子弹的重力加速度（由 setup 注入，默认 9.8）
@export var gravity: float = 9.8

# 子弹造成的伤害（由 setup 注入，解决之前的 Identifier 报错）
var damage: float = 10.0
var _damage_profile: Dictionary = {"biological": 1.0, "mechanical": 1.0, "armor": 1.0, "effects": {}}

# 子弹最长存活时间（秒），超时自动销毁，防止无限飞
@export var lifetime: float = 3.0

# 命中特效场景，preload 会在脚本加载时就准备好，避免运行时卡顿
const IMPACT_SCENE := preload("res://scenes/entities/impact.tscn")

# ==================== 节点引用 ====================
@onready var _lifetime_timer: Timer = $LifetimeTimer
@onready var _whiz_player: AudioStreamPlayer3D = $WhizSound

var _whiz_sound: AudioStream = null
var _whiz_for_player: bool = false
var _whiz_played: bool = false


func _ready() -> void:
	# 节点进入场景树后，配置生命周期计时器
	_lifetime_timer.wait_time = lifetime
	_lifetime_timer.one_shot = true
	# 绑定超时信号到 queue_free（销毁自己）
	_lifetime_timer.timeout.connect(queue_free)
	_lifetime_timer.start()


# ==================== 外部注入接口 ====================
# 发射方（WeaponController）在 add_child 之后立刻调用这个方法
# p_extra_velocity：叠加给子弹的外部速度（目前用于补偿玩家移动，y 分量会被忽略）
func setup(direction: Vector3, p_damage: float = 10.0, p_speed: float = 60.0, p_gravity: float = 9.8, p_extra_velocity: Vector3 = Vector3.ZERO, p_whiz_sound: AudioStream = null, p_whiz_for_player: bool = false, p_damage_profile: Dictionary = {}) -> void:
	# 防止零向量导致 look_at 报错
	if direction.length() < 0.001:
		return
		
	# 保存初始方向
	_direction = direction.normalized()
	
	# 注入伤害、重力、速度
	damage = p_damage
	gravity = p_gravity
	_damage_profile = p_damage_profile if not p_damage_profile.is_empty() else _damage_profile
	_velocity = _direction * p_speed
	_whiz_sound = p_whiz_sound
	_whiz_for_player = p_whiz_for_player
	# 只叠加水平方向：跳/落不应该把子弹往上下带
	_velocity.x += p_extra_velocity.x
	_velocity.z += p_extra_velocity.z
	
	# 让投射物模型朝向真实飞行方向（叠加了移动补偿后，与准星方向会有极小夹角）
	var look_dir := _velocity.normalized()
	if look_dir.length() > 0.001:
		look_at(global_position + look_dir, Vector3.UP)


func _physics_process(delta: float) -> void:
	# 核心物理逻辑：每帧给垂直方向（Y轴）减去重力，产生下坠效果
	_velocity.y -= gravity * delta

	_try_play_whiz()

	# 每帧让子弹沿当前速度向量移动，并检测碰撞
	var collision := move_and_collide(_velocity * delta)
	if collision:
		# 碰到任何物体，进入命中处理
		_on_hit(collision)


# 敌人子弹从玩家附近掠过时播放呼啸；玩家自己的子弹不播
func _try_play_whiz() -> void:
	if _whiz_played or not _whiz_for_player or _whiz_sound == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if global_position.distance_to(player.global_position + Vector3.UP * 1.0) > 3.0:
		return
	_whiz_played = true
	_whiz_player.stream = _whiz_sound
	_whiz_player.play()


# ==================== 命中处理 ====================
func _on_hit(collision: KinematicCollision3D) -> void:
	# 取出被撞到的物体
	var collider := collision.get_collider()

	# 如果对方实现了 take_damage_typed 接口，就带上子弹类型系数
	if collider and collider.has_method("take_damage_typed"):
		collider.take_damage_typed(damage, _damage_profile, collision.get_position(), _direction)
	elif collider and collider.has_method("take_damage"):
		collider.take_damage(damage, collision.get_position(), _direction)

	# 生成命中粒子特效
	_spawn_impact(collision.get_position(), collision.get_normal())

	# 无论撞到什么都销毁自己
	queue_free()


func _spawn_impact(pos: Vector3, normal: Vector3) -> void:
	# 生成特效节点
	var impact := IMPACT_SCENE.instantiate()
	# 加到当前场景根节点，不挂在子弹下面，因为子弹马上要销毁了
	get_tree().current_scene.add_child(impact)
	# 放在命中位置，稍微沿法线往外推一点点，避免粒子嵌在墙里
	impact.global_position = pos + normal * 0.02
