extends CharacterBody3D


# ==================== 信号 ====================
# 血量变化时发出，供 HUD 订阅更新血量条
signal health_changed(current: float, maximum: float)

# ==================== 可配置参数 ====================
@export var max_health: float = 100.0     # 玩家最大血量

# ==================== 运行时状态 ====================
var _health: float = 0.0
var _is_dead: bool = false
var _footstep_timer: float = 0.0

@export var move_speed: float = 5.0
@export var acceleration: float = 12.0
@export var jump_velocity: float = 4.5

var mouse_sensitivity: float = 0.002

@onready var head: Node3D = $Head
@onready var inventory: Inventory = $Inventory
@onready var health_component: HealthComponent = $HealthComponent


var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_to_group("player")

	if health_component != null:
		health_component.max_health = max_health
		health_component.health_changed.connect(_on_health_changed)
		health_component.died.connect(_on_health_died)
		_health = health_component.current_health
	else:
		_health = max_health

	health_changed.emit(_health, max_health)

	mouse_sensitivity = Settings.get_mouse_sensitivity()
	if not Settings.mouse_sensitivity_changed.is_connected(_on_sensitivity_changed):
		Settings.mouse_sensitivity_changed.connect(_on_sensitivity_changed)


func _unhandled_input(event: InputEvent) -> void:
	# 鼠标可见时（搜刮/背包/菜单）不处理视角与开火
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))

	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("drop_weapon"):
		var wc := get_tree().get_first_node_in_group("weapon_controller")
		if wc:
			wc.drop_current_weapon()
		return

	if event.is_action_pressed("interact"):
		_handle_interact()
		return


func _handle_interact() -> void:
	var ray: RayCast3D = $Head/Camera3D/InteractRay
	if not ray.is_colliding():
		return

	var collider = ray.get_collider()
	if collider != null and collider.has_method("open_loot"):
		collider.open_loot()
		# 防止同一个 E 事件又被搜刮窗口当成“关闭”
		get_viewport().set_input_as_handled()
		return
	if collider is PickupItem:
		var item_stack: ItemStack = collider.item_stack
		if item_stack == null:
			return

		if item_stack.item is WeaponData:
			var wc := get_tree().get_first_node_in_group("weapon_controller") as Node3D
			if wc:
				var success: bool = wc.try_pickup_weapon(item_stack)
				if success:
					collider.queue_free()
				else:
					if inventory.add(item_stack.item, item_stack.count, item_stack.weapon_state) == 0:
						print("武器槽已满，武器放入背包：", item_stack.item.display_name)
						collider.queue_free()
					else:
						print("武器槽和背包都满了！")
		else:
			if inventory.add(item_stack.item, item_stack.count, item_stack.weapon_state) == 0:
				print("物品放入背包：", item_stack.item.display_name)
				collider.queue_free()
			else:
				print("背包满了，无法放入！")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)
	if direction:
		horizontal_velocity = horizontal_velocity.lerp(direction * move_speed, acceleration * delta)
	else:
		horizontal_velocity = horizontal_velocity.lerp(Vector3.ZERO, acceleration * delta)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	move_and_slide()

	_emit_footstep_noise(delta)


# 跑动时周期性发出脚步声，供敌人听觉使用
func _emit_footstep_noise(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal_speed < 1.0:
		_footstep_timer = 0.0
		return

	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		_footstep_timer = 0.45
		EventBus.noise_emitted.emit(global_position, 8.0, "footstep")


# 供敌人/子弹调用的受伤接口：实际扣血与护甲减伤在 HealthComponent
func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _is_dead:
		return
	if health_component != null:
		health_component.take_damage(amount, hit_position, hit_direction)


func _on_health_changed(current: float, maximum: float) -> void:
	_health = current
	health_changed.emit(_health, maximum)


func _on_health_died() -> void:
	_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	EventBus.player_died.emit()


func _on_sensitivity_changed(value: float) -> void:
	mouse_sensitivity = value
