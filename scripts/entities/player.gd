extends CharacterBody3D


# ==================== 信号 ====================
# 血量变化时发出，供 HUD 订阅更新血量条
signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal sprint_changed(active: bool)

# ==================== 可配置参数 ====================
@export var max_health: float = 100.0     # 玩家最大血量

# ==================== 运行时状态 ====================
var _health: float = 0.0
var _is_dead: bool = false
var _footstep_timer: float = 0.0

@export var move_speed: float = 5.0
@export var acceleration: float = 12.0
@export var jump_velocity: float = 4.5
@export var jump_stamina_cost: float = 8.0   # 跳跃体力消耗（0 = 不消耗；体力不足时跳不起来）

# ==================== 下蹲 ====================
@export var crouch_height: float = 1.2       # 蹲下时胶囊高度
@export var crouch_eye_height: float = 0.25  # 蹲下时头部相对高度
@export var stand_eye_height: float = 0.9    # 站立时头部相对高度
@export var crouch_speed_mult: float = 0.5   # 蹲下移速倍率
@export var crouch_transition: float = 14.0  # 蹲/站镜头过渡速度

var _crouching: bool = false
var _stand_height: float = 1.8
var _capsule: CapsuleShape3D = null
var _collision_shape: CollisionShape3D = null

# ==================== 调试功能（F1 面板）====================
@export var debug_speed_mult: float = 2.5    # 加速移动倍率
@export var fly_speed: float = 12.0          # 飞行速度

var _god_mode: bool = false
var _flying: bool = false
var _debug_speed: bool = false
var _saved_collision_mask: int = 0

# ==================== 奔跑 / 体力 ====================
@export var sprint_speed_base: float = 1.55      # 1 级奔跑倍率
@export var stamina_max_base: float = 100.0      # 1 级体力上限
@export var stamina_drain: float = 16.0          # 每秒消耗
@export var stamina_regen_base: float = 11.0     # 1 级每秒恢复
@export var stamina_regen_delay: float = 0.7     # 停止消耗后多久开始回体力
@export var sprint_min_stamina: float = 15.0     # 起跑门槛：体力低于它不能进入奔跑（防止见底后反复抖动）

var _stamina: float = 0.0
var _sprinting: bool = false
var _regen_wait: float = 0.0
var _sprint_exp_timer: float = 0.0
var _endurance_exp_pool: float = 0.0
var _stamina_initialized: bool = false
var _bionics: PlayerBionics = null

# 互动检测：在准星前方用球形查询收集所有可互动物体（尸体/掉落物叠在一起时也能选）
@export var interact_range: float = 3.6
@export var interact_radius: float = 0.45

var _interact_candidates: Array[Node] = []
var _interact_index: int = 0
var _interact_signature: String = ""

var mouse_sensitivity: float = 0.0012

@onready var head: Node3D = $Head
@onready var inventory: Inventory = $Inventory
@onready var health_component: HealthComponent = $HealthComponent
@onready var _damage_controller: DamageController = $DamageController


var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_to_group("player")

	# 下蹲：复制一份胶囊形状，避免改到场景共享资源
	_collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _collision_shape != null and _collision_shape.shape is CapsuleShape3D:
		_capsule = (_collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_collision_shape.shape = _capsule
		_stand_height = _capsule.height
	if head != null:
		head.position.y = stand_eye_height

	if health_component != null:
		var mods: Array[BodyModifierData] = []
		if GameState.profile != null:
			for mod_id in GameState.profile.body_modifications:
				var mod := ContentRegistry.get_body_mod(mod_id)
				if mod != null:
					mods.append(mod)
		health_component.body_modifiers = mods
		var turn_health_mult := TurnService.get_effect_multiplier("max_health_mult")
		health_component.configure_max_health(max_health * turn_health_mult)
		if GameFeatures.DISABILITY_ENABLED and GameState.profile != null:
			health_component.apply_blacked_parts(GameState.profile.blacked_parts)
		health_component.health_changed.connect(_on_health_changed)
		health_component.died.connect(_on_health_died)
		_health = health_component.current_health
	else:
		_health = max_health

	health_changed.emit(_health, health_component.max_health if health_component != null else max_health)

	_bionics = PlayerBionics.new()
	_bionics.name = "PlayerBionics"
	add_child(_bionics)
	_bionics.setup(self)


# 局内安装/卸下身体改造后，重新应用 modifier
func get_bionics() -> PlayerBionics:
	return _bionics


func bionic_modifier(kind: String) -> float:
	return _bionics.modifier(kind) if _bionics != null else 1.0

func refresh_body_modifications() -> void:
	if health_component == null:
		return
	var mods: Array[BodyModifierData] = []
	if GameState.profile != null:
		for mod_id in GameState.profile.body_modifications:
			var mod := ContentRegistry.get_body_mod(mod_id)
			if mod != null:
				mods.append(mod)
	health_component.apply_body_modifiers(mods)
	if _bionics != null:
		_bionics.reload_from_profile()
	_health = health_component.current_health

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

	# 多个可互动物体叠在一起时，滚轮切换选中项
	if event is InputEventMouseButton and event.pressed and _interact_candidates.size() > 1:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_interact(-1)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_interact(1)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("drop_weapon"):
		var wc := get_tree().get_first_node_in_group("weapon_controller")
		if wc:
			wc.drop_current_weapon()
		return

	if event.is_action_pressed("interact"):
		_handle_interact()
		return


func _handle_interact() -> void:
	_update_interaction_targets()
	if _interact_candidates.is_empty():
		return

	_interact_index = clampi(_interact_index, 0, _interact_candidates.size() - 1)
	var target := _interact_candidates[_interact_index]
	if target == null or not is_instance_valid(target):
		return
	if target is PickupItem:
		# 容器类掉落物：先打开搜刮窗口，而不是整堆捡起
		if target.is_searchable():
			target.open_loot()
			get_viewport().set_input_as_handled()
			_clear_interact_hud()
		else:
			_collect_pickup(target)
		return
	if target.has_method("interact"):
		target.interact()
		get_viewport().set_input_as_handled()
		_clear_interact_hud()
		return
	if target.has_method("open_loot"):
		target.open_loot()
		# 防止同一个 E 事件又被搜刮窗口当成“关闭”
		get_viewport().set_input_as_handled()
		_clear_interact_hud()


func _collect_pickup(pickup: PickupItem) -> void:
	var item_stack: ItemStack = pickup.item_stack
	if item_stack == null:
		return

	if item_stack.item is WeaponData:
		var wc := get_tree().get_first_node_in_group("weapon_controller") as Node3D
		if wc:
			var success: bool = wc.try_pickup_weapon(item_stack)
			if success:
				pickup.queue_free()
				_clear_interact_hud()
			else:
				if inventory.add(item_stack.item, item_stack.count, item_stack.weapon_state) == 0:
					print("武器槽已满，武器放入背包：", item_stack.item.display_name)
					pickup.queue_free()
					_clear_interact_hud()
				else:
					print("武器槽和背包都满了！")
	else:
		if inventory.add_stack(item_stack) == 0:
			print("物品放入背包：", item_stack.item.display_name)
			pickup.queue_free()
			_clear_interact_hud()
		else:
			print("背包满了，无法放入！")


func _update_interaction_targets() -> void:
	if _is_dead or get_tree().paused:
		_clear_interact_hud()
		return

	var camera := $Head/Camera3D as Camera3D
	if camera == null:
		_clear_interact_hud()
		return

	var previous: Node = null
	if _interact_index >= 0 and _interact_index < _interact_candidates.size():
		previous = _interact_candidates[_interact_index]

	var space := get_world_3d().direct_space_state
	var forward := -camera.global_transform.basis.z
	var seen: Dictionary = {}
	var found: Array[Node] = []
	var sphere := SphereShape3D.new()
	sphere.radius = interact_radius

	for step in [0.8, 1.4, 2.0, 2.6, 3.2]:
		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = sphere
		params.transform = Transform3D(Basis(), camera.global_position + forward * minf(step, interact_range))
		params.collision_mask = 22 # Enemy(2) + World(4) + Interactable(16)
		params.collide_with_areas = true
		params.collide_with_bodies = true
		params.exclude = [get_rid()]

		for hit in space.intersect_shape(params, 32):
			var collider = hit.get("collider")
			if collider == null or not is_instance_valid(collider) or collider == self:
				continue
			var key: int = int(collider.get_instance_id())
			if seen.has(key):
				continue
			seen[key] = true
			if not collider.has_method("get_interact_label"):
				continue
			var label := str(collider.get_interact_label())
			if label == "":
				continue
			if camera.global_position.distance_to(collider.global_position) > interact_range + 0.6:
				continue
			if not _has_interact_line_of_sight(camera, collider):
				continue
			found.append(collider)

	found.sort_custom(func(a: Node, b: Node) -> bool:
		return camera.global_position.distance_to(a.global_position) < camera.global_position.distance_to(b.global_position)
	)
	_interact_candidates = found

	if _interact_candidates.is_empty():
		_interact_index = 0
		_clear_interact_hud()
		return

	_interact_index = 0
	if previous != null:
		for i in range(_interact_candidates.size()):
			if _interact_candidates[i] == previous:
				_interact_index = i
				break
	_refresh_interact_hud()


func _has_interact_line_of_sight(camera: Camera3D, target: Node) -> bool:
	if not (target is Node3D):
		return false
	var target_position: Vector3 = (target as Node3D).global_position + Vector3.UP * 0.8
	if target.has_method("get_interact_position"):
		target_position = target.get_interact_position()
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, target_position, 4)
	# 可交互物本身可能也在 World 层（例如门），不能让它挡住自己的视线检测
	var exclude: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		var target_body := target as CollisionObject3D
		exclude.append(target_body.get_rid())
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _refresh_interact_hud(force: bool = false) -> void:
	var labels: Array[String] = []
	for candidate in _interact_candidates:
		if candidate != null and is_instance_valid(candidate) and candidate.has_method("get_interact_label"):
			var label := str(candidate.get_interact_label())
			if label != "":
				labels.append(label)
	var signature := "%d|%d|%s" % [_interact_candidates.size(), _interact_index, "|".join(labels)]
	if not force and signature == _interact_signature:
		return
	_interact_signature = signature
	var hud = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_interact"):
		hud.show_interact(labels, _interact_index)


func _clear_interact_hud() -> void:
	_interact_candidates.clear()
	_interact_index = 0
	_interact_signature = ""
	var hud = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("hide_interact"):
		hud.hide_interact()


func _cycle_interact(direction: int) -> void:
	if _interact_candidates.size() <= 1:
		return
	_interact_index = posmod(_interact_index + direction, _interact_candidates.size())
	_refresh_interact_hud(true)


func _physics_process(delta: float) -> void:
	if not _stamina_initialized:
		_init_stamina()

	# 调试飞行：无重力、无碰撞（穿墙），空格上升 / 蹲键下降
	if _flying:
		_process_flying(delta)
		_update_interaction_targets()
		return

	var limb := health_component.get_limb_penalties() if health_component != null else {"move_speed": 1.0, "jump": 1.0}
	_update_crouch(delta)
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump"):
		try_jump()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	# 起跑要在地面 + 体力过门槛；蹲下时不能起跑；已经在跑时跳起来不打断冲刺
	var want_sprint := Input.is_action_pressed("sprint") and direction.length() > 0.1 and not _crouching
	var sprinting := want_sprint and (_sprinting or (is_on_floor() and _stamina >= sprint_min_stamina))
	if sprinting != _sprinting:
		_sprinting = sprinting
		sprint_changed.emit(sprinting)

	var speed := move_speed * float(limb["move_speed"]) * _encumbrance_speed_multiplier() * _overweight_speed_multiplier()
	speed *= get_move_speed_multiplier() * (_bionics.move_multiplier() if _bionics != null else 1.0)

	var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)
	if direction:
		horizontal_velocity = horizontal_velocity.lerp(direction * speed, acceleration * delta)
	else:
		horizontal_velocity = horizontal_velocity.lerp(Vector3.ZERO, acceleration * delta)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	move_and_slide()

	_update_stamina(delta)
	_emit_footstep_noise(delta)
	_update_interaction_targets()


# ==================== 调试飞行 ====================
func _process_flying(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := fly_speed * (debug_speed_mult if _debug_speed else 1.0)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	var vertical := 0.0
	if Input.is_action_pressed("jump"):
		vertical += 1.0
	if Input.is_action_pressed("crouch"):
		vertical -= 1.0
	velocity.y = vertical * speed
	move_and_slide()


# ==================== 下蹲 ====================
func _update_crouch(delta: float) -> void:
	var want := Input.is_action_pressed("crouch")
	if want and not _crouching:
		_set_crouching(true)
	elif not want and _crouching and can_stand():
		_set_crouching(false)

	if head != null:
		var target := crouch_eye_height if _crouching else stand_eye_height
		head.position.y = lerpf(head.position.y, target, clampf(crouch_transition * delta, 0.0, 1.0))


func _set_crouching(active: bool) -> void:
	if _crouching == active:
		return
	_crouching = active
	if _capsule != null:
		_capsule.height = crouch_height if active else _stand_height
	if _collision_shape != null:
		var current_height := crouch_height if active else _stand_height
		_collision_shape.position.y = -((_stand_height - current_height) * 0.5)
	if active:
		_sprinting = false
		sprint_changed.emit(false)


func is_crouching() -> bool:
	return _crouching


# 头顶有东西时不能站起来；用蹲姿胶囊向上移动 身高差 来测试
func can_stand() -> bool:
	if not _crouching:
		return true
	var rise := _stand_height - crouch_height
	if rise <= 0.0:
		return true
	return not test_move(global_transform, Vector3.UP * rise)


# ==================== 调试开关（F1）====================
func set_god_mode(enabled: bool) -> void:
	if _god_mode == enabled:
		return
	_god_mode = enabled
	if enabled:
		# 让场上敌人立刻放弃目标，之后也不会感知到玩家
		for enemy_node in get_tree().get_nodes_in_group("enemy"):
			if enemy_node.has_method("force_calm"):
				enemy_node.force_calm()


func is_god_mode() -> bool:
	return _god_mode


func set_flying(enabled: bool) -> void:
	if _flying == enabled:
		return
	_flying = enabled
	if enabled:
		_saved_collision_mask = collision_mask
		collision_mask = 0
		_force_stand()
		_sprinting = false
		sprint_changed.emit(false)
		velocity.y = 0.0
	else:
		collision_mask = _saved_collision_mask if _saved_collision_mask != 0 else 5
		velocity.y = 0.0


func is_flying() -> bool:
	return _flying


func _force_stand() -> void:
	_crouching = false
	if _capsule != null:
		_capsule.height = _stand_height
	if _collision_shape != null:
		_collision_shape.position.y = 0.0
	if head != null:
		head.position.y = stand_eye_height


func set_debug_speed(enabled: bool) -> void:
	_debug_speed = enabled


func is_debug_speed() -> bool:
	return _debug_speed


# 下蹲 / 调试加速 / 奔跑的移速倍率（供测试和 UI 显示）
func get_move_speed_multiplier() -> float:
	var mult := 1.0
	if _crouching:
		mult *= crouch_speed_mult
	if _debug_speed:
		mult *= debug_speed_mult
	if _sprinting:
		mult *= get_sprint_multiplier()
	mult *= TurnService.get_effect_multiplier("move_speed_mult")
	return mult


# 起跳：必须在地面且体力够；返回是否真的跳了。输入和自动化测试都走这里。
func try_jump() -> bool:
	if _is_dead or _flying or _crouching or not is_on_floor():
		return false
	if jump_stamina_cost > 0.0 and get_stamina() < jump_stamina_cost:
		return false
	var limb := health_component.get_limb_penalties() if health_component != null else {"move_speed": 1.0, "jump": 1.0}
	velocity.y = jump_velocity * float(limb["jump"])
	if jump_stamina_cost > 0.0:
		consume_stamina(jump_stamina_cost)
	return true


# 跑动时周期性发出脚步声，供敌人听觉使用
func _emit_footstep_noise(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or horizontal_speed < 1.0:
		_footstep_timer = 0.0
		return

	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		_footstep_timer = 0.55 if _crouching else (0.32 if _sprinting else 0.45)
		var radius := 4.5 if _crouching else (14.0 if _sprinting else 8.0)
		EventBus.noise_emitted.emit(global_position, radius, "footstep")


# 供敌人/子弹调用的受伤接口：实际扣血与护甲减伤在 HealthComponent
func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _is_dead or _god_mode:
		return
	if health_component != null:
		health_component.take_damage(amount, hit_position, hit_direction)


func take_damage_typed(amount: float, damage_profile: Dictionary, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _is_dead or _god_mode:
		return
	if health_component != null:
		var part := health_component._hit_part(hit_position)
		health_component.take_damage(amount, hit_position, hit_direction, "", damage_profile)
		if _damage_controller != null:
			_damage_controller.apply_from_profile(damage_profile, HealthComponent.PART_IDS[part])


func _on_health_changed(current: float, maximum: float) -> void:
	_health = current
	health_changed.emit(_health, maximum)


func _on_health_died() -> void:
	_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	if _sprinting:
		_sprinting = false
		sprint_changed.emit(false)
	EventBus.player_died.emit()


func _on_sensitivity_changed(value: float) -> void:
	mouse_sensitivity = value


# 穿着累赘：越重越慢（最多 -35%）
func _encumbrance_speed_multiplier() -> float:
	var equipment := get_node_or_null("EquipmentComponent")
	if equipment == null or not equipment.has_method("get_encumbrance_penalty"):
		return 1.0
	return 1.0 - float(equipment.get_encumbrance_penalty()) * 0.7

# 负重：重量可以超，超了扣移速（最多 -60%）
func get_carried_weight() -> float:
	if inventory == null:
		return 0.0
	var total := inventory.get_total_weight()
	var equipment := get_node_or_null("EquipmentComponent")
	if equipment != null:
		for stack in equipment.get_equipped_stacks():
			if stack == null or stack.item == null:
				continue
			total += stack.item.weight
			total += stack.get_contents_weight()
	return total


# 承重上限：背包上限 + 各穿戴容器建议承重
func get_weight_capacity() -> float:
	if inventory == null:
		return 0.0
	var total := inventory.max_weight
	var equipment := get_node_or_null("EquipmentComponent")
	if equipment != null:
		for stack in equipment.get_equipped_stacks():
			if stack == null:
				continue
			var gear := stack.item as GearData
			if gear != null:
				total += gear.storage_max_weight
	return maxf(total, 1.0)


func is_overweight() -> bool:
	return get_carried_weight() > get_weight_capacity()


func _overweight_speed_multiplier() -> float:
	var capacity := get_weight_capacity()
	var ratio := get_carried_weight() / maxf(capacity, 0.01)
	var over := clampf(ratio - 1.0, 0.0, 1.0)
	return 1.0 - over * 0.6

# ==================== 奔跑 / 体力 ====================
func _skill_level(skill_id: String) -> int:
	var ss := get_tree().get_first_node_in_group("skill_system")
	if ss != null and ss.has_method("get_skill_level"):
		return int(ss.get_skill_level(skill_id))
	return 1


# 耐力等级：体力上限
func get_stamina_max() -> float:
	var base := stamina_max_base + 6.0 * float(_skill_level("endurance") - 1)
	return base * TurnService.get_effect_multiplier("stamina_max_mult")


# 耐力等级：恢复速度
func get_stamina_regen() -> float:
	return stamina_regen_base * (1.0 + 0.08 * float(_skill_level("endurance") - 1))


# 奔跑等级：速度倍率
func get_sprint_multiplier() -> float:
	return sprint_speed_base + 0.03 * float(_skill_level("sprinting") - 1)


func get_stamina() -> float:
	if not _stamina_initialized:
		_init_stamina()
	return _stamina


func get_stamina_ratio() -> float:
	var maximum := get_stamina_max()
	return clampf(_stamina / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0


func is_sprinting() -> bool:
	return _sprinting


func _init_stamina() -> void:
	_stamina = get_stamina_max()
	_stamina_initialized = true
	stamina_changed.emit(_stamina, get_stamina_max())


# 外部消耗体力（跳跃/受击等以后可接）：同样计入耐力经验
func consume_stamina(amount: float) -> void:
	if amount <= 0.0:
		return
	_stamina = maxf(_stamina - amount, 0.0)
	_endurance_exp_pool += amount
	_regen_wait = stamina_regen_delay
	_emit_endurance_exp()
	stamina_changed.emit(_stamina, get_stamina_max())


# 每消耗 5 点体力换 1 点耐力经验；不足 5 的零头留在池子里，攒够再结算
func _emit_endurance_exp() -> void:
	var points := int(floorf(_endurance_exp_pool / 5.0))
	if points <= 0:
		return
	_endurance_exp_pool -= 5.0 * float(points)
	EventBus.skill_exp_gained.emit("endurance", float(points))


func _update_stamina(delta: float) -> void:
	if not _stamina_initialized:
		_init_stamina()
	var maximum := get_stamina_max()
	_stamina = minf(_stamina, maximum)
	if _bionics != null and _bionics.infinite_stamina():
		_stamina = maximum
		stamina_changed.emit(_stamina, maximum)
		return

	if _sprinting:
		# 只有在地面才真正消耗体力；跳起来保持冲刺状态但不扣（落地继续跑）
		if is_on_floor():
			var drain: float = stamina_drain * delta
			_stamina = maxf(_stamina - drain, 0.0)
			_endurance_exp_pool += drain
			_regen_wait = stamina_regen_delay

			_sprint_exp_timer += delta
			if _sprint_exp_timer >= 1.0:
				_sprint_exp_timer -= 1.0
				EventBus.skill_exp_gained.emit("sprinting", 4.0)

			_emit_endurance_exp()
		stamina_changed.emit(_stamina, maximum)

		if _stamina <= 0.0:
			_sprinting = false
			sprint_changed.emit(false)
		return

	if _regen_wait > 0.0:
		_regen_wait = maxf(_regen_wait - delta, 0.0)
		return
	if _stamina < maximum:
		_stamina = minf(_stamina + get_stamina_regen() * delta, maximum)
		stamina_changed.emit(_stamina, maximum)
