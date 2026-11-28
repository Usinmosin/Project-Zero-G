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
# 命中音效默认值；AmmoData 里可按弹种覆盖
const IMPACT_HARD_SOUND := preload("res://audio/sfx/impact_hard.wav")
const IMPACT_FLESH_SOUND := preload("res://audio/sfx/impact_flesh.wav")

# ==================== 节点引用 ====================
@onready var _lifetime_timer: Timer = $LifetimeTimer
@onready var _whiz_player: AudioStreamPlayer3D = $WhizSound

var _whiz_sound: AudioStream = null
var _whiz_for_player: bool = false
var _whiz_played: bool = false
var _impact_sound: AudioStream = null
var _impact_flesh_sound: AudioStream = null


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
func setup(direction: Vector3, p_damage: float = 10.0, p_speed: float = 60.0, p_gravity: float = 9.8, p_extra_velocity: Vector3 = Vector3.ZERO, p_whiz_sound: AudioStream = null, p_whiz_for_player: bool = false, p_damage_profile: Dictionary = {}, p_visual: ProjectileVisualData = null, p_impact_sound: AudioStream = null, p_impact_flesh_sound: AudioStream = null) -> void:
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
	_impact_sound = p_impact_sound
	_impact_flesh_sound = p_impact_flesh_sound
	# 只叠加水平方向：跳/落不应该把子弹往上下带
	_velocity.x += p_extra_velocity.x
	_velocity.z += p_extra_velocity.z
	
	# 让投射物模型朝向真实飞行方向（叠加了移动补偿后，与准星方向会有极小夹角）
	var look_dir := _velocity.normalized()
	if look_dir.length() > 0.001:
		look_at(global_position + look_dir, Vector3.UP)

	_apply_visual(p_visual)


# 应用武器指定的弹丸样式；为空时用默认暖白曳光
func _apply_visual(visual: ProjectileVisualData) -> void:
	var style := visual if visual != null else ProjectileVisualData.default_visual()

	var core := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if core != null:
		var sphere := SphereMesh.new()
		sphere.radius = maxf(style.radius, 0.004)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		core.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = style.core_color
		mat.emission_enabled = true
		mat.emission = style.core_color
		mat.emission_energy_multiplier = maxf(style.emission_energy, 0.0)
		core.material_override = mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var trail := get_node_or_null("Trail") as MeshInstance3D
	if trail != null:
		trail.visible = style.trail_enabled
		if style.trail_enabled:
			var box := BoxMesh.new()
			box.size = Vector3(style.trail_width, style.trail_width, maxf(style.trail_length, 0.05))
			trail.mesh = box
			trail.position = Vector3(0.0, 0.0, box.size.z * 0.5)
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			tmat.albedo_color = style.trail_color
			tmat.emission_enabled = true
			tmat.emission = style.trail_color
			tmat.emission_energy_multiplier = 2.5
			trail.material_override = tmat
			trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if style.light_enabled:
		var light := get_node_or_null("BulletLight") as OmniLight3D
		if light == null:
			light = OmniLight3D.new()
			light.name = "BulletLight"
			add_child(light)
		light.light_color = style.light_color
		light.light_energy = style.light_energy
		light.omni_range = style.light_range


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
	if global_position.distance_to(player.global_position + Vector3.UP * 1.0) > 10.0:
		return
	_whiz_played = true
	_whiz_player.stream = _whiz_sound
	_whiz_player.pitch_scale = randf_range(0.95, 1.06)
	_whiz_player.play()


# ==================== 命中处理 ====================
func _on_hit(collision: KinematicCollision3D) -> void:
	# 取出被撞到的物体
	var collider := collision.get_collider()
	var flesh := collider != null and collider.has_method("take_damage_typed")

	# 如果对方实现了 take_damage_typed 接口，就带上子弹类型系数
	if collider and collider.has_method("take_damage_typed"):
		collider.take_damage_typed(damage, _damage_profile, collision.get_position(), _direction)
	elif collider and collider.has_method("take_damage"):
		collider.take_damage(damage, collision.get_position(), _direction)

	# 命中音效和粒子分开：声音挂在命中点，粒子走 Impact 场景
	_spawn_impact_sound(collision.get_position(), flesh)
	_spawn_impact(collision.get_position(), collision.get_normal())
	if not flesh:
		BulletHoles.spawn(collision.get_position(), collision.get_normal())

	# 无论撞到什么都销毁自己
	queue_free()


# 命中点一次性 3D 音效；子弹马上销毁，所以做成独立节点
func _spawn_impact_sound(pos: Vector3, flesh: bool) -> void:
	if get_tree().get_nodes_in_group("impact_sfx").size() >= 24:
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var stream := _impact_flesh_sound if flesh else _impact_sound
	if stream == null:
		stream = IMPACT_FLESH_SOUND if flesh else IMPACT_HARD_SOUND
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"SFX"
	player.unit_size = 12.0
	player.max_distance = 80.0
	player.volume_db = 2.0
	player.pitch_scale = randf_range(0.9, 1.1)
	player.add_to_group("impact_sfx")
	root.add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()


func _spawn_impact(pos: Vector3, normal: Vector3) -> void:
	# 生成特效节点
	var impact := IMPACT_SCENE.instantiate()
	# 加到当前场景根节点，不挂在子弹下面，因为子弹马上要销毁了
	get_tree().current_scene.add_child(impact)
	# 放在命中位置，稍微沿法线往外推一点点，避免粒子嵌在墙里
	impact.global_position = pos + normal * 0.02
