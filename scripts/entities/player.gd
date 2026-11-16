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

# 互动检测：在准星前方用球形查询收集所有可互动物体（尸体/掉落物叠在一起时也能选）
@export var interact_range: float = 3.6
@export var interact_radius: float = 0.45

var _interact_candidates: Array[Node] = []
var _interact_index: int = 0
var _interact_signature: String = ""

var mouse_sensitivity: float = 0.002

@onready var head: Node3D = $Head
@onready var inventory: Inventory = $Inventory
@onready var health_component: HealthComponent = $HealthComponent
@onready var _damage_controller: DamageController = $DamageController


var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_to_group("player")

	if health_component != null:
		var mods: Array[BodyModifierData] = []
		if GameState.profile != null:
			for mod_id in GameState.profile.body_modifications:
				var mod := ContentRegistry.get_body_mod(mod_id)
				if mod != null:
					mods.append(mod)
		health_component.body_modifiers = mods
		health_component.configure_max_health(max_health)
		if GameFeatures.DISABILITY_ENABLED and GameState.profile != null:
			health_component.apply_blacked_parts(GameState.profile.blacked_parts)
		health_component.health_changed.connect(_on_health_changed)
		health_component.died.connect(_on_health_died)
		_health = health_component.current_health
	else:
		_health = max_health

	health_changed.emit(_health, health_component.max_health if health_component != null else max_health)


# 局内安装/卸下身体改造后，重新应用 modifier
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
	query.exclude = [get_rid()]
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
	var limb := health_component.get_limb_penalties() if health_component != null else {"move_speed": 1.0, "jump": 1.0}
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity * float(limb["jump"])

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := move_speed * float(limb["move_speed"]) * _encumbrance_speed_multiplier() * _overweight_speed_multiplier()

	var horizontal_velocity := Vector3(velocity.x, 0, velocity.z)
	if direction:
		horizontal_velocity = horizontal_velocity.lerp(direction * speed, acceleration * delta)
	else:
		horizontal_velocity = horizontal_velocity.lerp(Vector3.ZERO, acceleration * delta)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	move_and_slide()

	_emit_footstep_noise(delta)
	_update_interaction_targets()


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


func take_damage_typed(amount: float, damage_profile: Dictionary, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _is_dead:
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