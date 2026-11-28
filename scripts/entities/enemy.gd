extends CharacterBody3D
class_name Enemy

# ==================== 人形敌人 ====================
# 行为完全由 EnemyData（静态数据）+ 状态机驱动：
#   MELEE  ：idle -> chase -> attack_melee
#   RANGED ：idle -> chase -> attack_ranged（用装备栏里的武器射击）
# 装备栏由通用 EquipmentComponent 管理，尸体搜刮时可以拿走武器/护甲。

@onready var _mesh: MeshInstance3D = $MeshInstance3D
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
@onready var _body_sprite: Sprite3D = get_node_or_null("BodySprite") as Sprite3D
@onready var _label: Label3D = $Label3D
@onready var _state_machine: EnemyStateMachine = $StateMachine
@onready var _equipment: EquipmentComponent = $EquipmentComponent
@onready var _health_component: HealthComponent = $HealthComponent
@onready var _perception: EnemyPerception = $Perception
@onready var _tactics: EnemyTacticsComponent = $Tactics
@onready var _hitboxes: Node3D = $Hitboxes
@onready var _damage_controller: DamageController = $DamageController
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _shoot_player: AudioStreamPlayer3D = $ShootSound
var _muzzle_light: MuzzleFlashLight = null

const BLOOD_SPRAY_SCENE := preload("res://scenes/effects/blood_spray.tscn")
var _scream_player: AudioStreamPlayer3D = null
var _scream_cd: float = 0.0
var _last_scream_index: int = -1
var _emp_stun_left: float = 0.0

# ==================== 配置（EnemyData 优先，导出值只是兜底） ====================
@export var enemy_data: EnemyData
@export var max_health: float = 30.0
@export var move_speed: float = 2.0
@export var damage: float = 10.0
@export var attack_range: float = 1.5
@export var attack_interval: float = 1.0

# ==================== 运行时状态 ====================
var _health: float = 0.0
var _is_dead: bool = false
var _player: Node3D = null
var carried_items: Array[ItemStack] = []

var _base_material: StandardMaterial3D
var _flash_material: StandardMaterial3D
var _is_flashing: bool = false

var _attack_cooldown: float = 0.0
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0

# 感知 / 巡逻 / 搜索
var _last_known_position: Vector3 = Vector3.ZERO
var _has_last_known: bool = false
var _last_known_age: float = 0.0
var _patrol_points: Array[Vector3] = []
var _patrol_index: int = 0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("enemy")
	_health_component.configure_max_health(_data_health())
	_configure_body_plan()
	if enemy_data != null and not enemy_data.is_biological:
		_health_component.set_all_part_types("mechanical")
	_health = _health_component.current_health
	if not _health_component.health_changed.is_connected(_on_health_changed):
		_health_component.health_changed.connect(_on_health_changed)
	if not _health_component.died.is_connected(_on_health_died):
		_health_component.died.connect(_on_health_died)
	_player = get_tree().get_first_node_in_group("player")
	_setup_scream_player()
	_setup_visuals()
	_build_carried_items()
	_setup_equipment()
	_setup_tactics()
	_setup_patrol_points()
	_setup_state_machine()
	if not EventBus.noise_emitted.is_connected(_on_noise):
		EventBus.noise_emitted.connect(_on_noise)


# ==================== 初始化 ====================
# 非人形体型：换碰撞/占位网格/命中盒，并把生命集中到核心部位
func _configure_body_plan() -> void:
	if enemy_data == null or enemy_data.is_humanoid():
		return

	var plan := enemy_data.body_plan
	var radius := maxf(enemy_data.body_radius, 0.15)
	var height := maxf(enemy_data.body_height, 0.3)
	var offset_y := maxf(enemy_data.body_offset_y, height * 0.5)

	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	_collision_shape.shape = shape
	_collision_shape.position = Vector3(0.0, offset_y, 0.0)

	var mesh: Mesh
	if plan == EnemyData.BodyPlan.TURRET:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius * 0.6
		cylinder.bottom_radius = radius
		cylinder.height = height
		mesh = cylinder
	else:
		var capsule := CapsuleMesh.new()
		capsule.radius = radius * 0.9
		capsule.height = height * 0.9
		mesh = capsule
	_mesh.mesh = mesh
	_mesh.position = Vector3(0.0, offset_y, 0.0)
	_mesh.scale = Vector3.ONE
	if plan == EnemyData.BodyPlan.QUADRUPED:
		_mesh.scale = Vector3(1.35, 0.85, 2.0)
	elif plan == EnemyData.BodyPlan.DRONE:
		_mesh.scale = Vector3(1.0, 0.8, 1.0)
	_mesh.visible = true

	if _label != null:
		_label.position = Vector3(0.0, offset_y + height * 0.5 + 0.35, 0.0)
	if _body_sprite != null:
		_body_sprite.visible = enemy_data.sprite != null

	match plan:
		EnemyData.BodyPlan.QUADRUPED:
			_health_component.set_part_ratios([0.2, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0])
		EnemyData.BodyPlan.DRONE:
			_health_component.set_part_ratios([0.15, 0.85, 0.0, 0.0, 0.0, 0.0, 0.0])
		EnemyData.BodyPlan.TURRET:
			_health_component.set_part_ratios([0.1, 0.9, 0.0, 0.0, 0.0, 0.0, 0.0])

	_configure_hitboxes(plan, offset_y)


func _configure_hitboxes(plan: int, offset_y: float) -> void:
	var layout := {}
	match plan:
		EnemyData.BodyPlan.QUADRUPED:
			layout = {
				"Head": Vector3(0.0, offset_y, -0.62),
				"Thorax": Vector3(0.0, offset_y, 0.0),
				"Stomach": Vector3(0.0, offset_y, 0.58),
			}
		EnemyData.BodyPlan.DRONE:
			layout = {
				"Head": Vector3(0.0, offset_y + 0.15, -0.32),
				"Thorax": Vector3(0.0, offset_y, 0.0),
			}
		EnemyData.BodyPlan.TURRET:
			layout = {
				"Head": Vector3(0.0, offset_y + 0.32, 0.0),
				"Thorax": Vector3(0.0, offset_y, 0.0),
			}

	for part_name in ["Head", "Thorax", "Stomach", "LeftArm", "RightArm", "LeftLeg", "RightLeg"]:
		var hitbox := _hitboxes.get_node_or_null(part_name) as StaticBody3D
		if hitbox == null:
			continue
		var enabled := layout.has(part_name)
		hitbox.visible = enabled
		hitbox.collision_layer = 2 if enabled else 0
		if enabled:
			hitbox.position = layout[part_name]


func _setup_visuals() -> void:
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = _data_tint()
	_mesh.material_override = _base_material

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.15, 0.15)
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if _label != null:
		_label.text = enemy_data.display_name if enemy_data != null else ""

	# 临时立绘：有贴图就显示精灵、隐藏胶囊；非人形强制用占位网格
	var force_mesh := enemy_data != null and not enemy_data.is_humanoid() and enemy_data.sprite == null
	if _body_sprite != null and _body_sprite.texture != null and not force_mesh:
		var height := 1.85
		var modulate := Color.WHITE
		var hide_mesh := true
		if enemy_data != null:
			if enemy_data.sprite != null:
				_body_sprite.texture = enemy_data.sprite
			height = enemy_data.sprite_height
			modulate = enemy_data.sprite_modulate
			hide_mesh = enemy_data.hide_mesh
		_body_sprite.modulate = modulate
		var tex_size := _body_sprite.texture.get_size()
		if tex_size.y > 0.0:
			_body_sprite.pixel_size = height / tex_size.y
		_body_sprite.position = Vector3(0.0, height * 0.5, 0.0)
		_body_sprite.visible = true
		_mesh.visible = not hide_mesh
	else:
		_body_sprite = null


func _build_carried_items() -> void:
	carried_items.clear()
	if enemy_data == null:
		return
	for s in enemy_data.carried_items:
		if s != null and s.item != null:
			carried_items.append(_clone_stack(s))

	if enemy_data.ammo_drop_count > 0:
		# 掉落的子弹必须和敌人实际装备的武器口径一致
		var wd: WeaponData = enemy_data.primary_weapon
		if wd == null:
			wd = enemy_data.sidearm
		if wd != null:
			var ammo_id := ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
			var ammo: ItemData = ContentRegistry.get_item(ammo_id) if ammo_id != "" else null
			if ammo != null:
				var stack := ItemStack.new()
				stack.item = ammo
				stack.count = enemy_data.ammo_drop_count
				carried_items.append(stack)


func _setup_equipment() -> void:
	if enemy_data == null:
		return
	if enemy_data.equipment_layout != null:
		_equipment.layout = enemy_data.equipment_layout
	_equipment.ensure_slots()

	_equip_from_data(enemy_data.primary_weapon)
	_equip_from_data(enemy_data.sidearm)
	_equip_from_data(enemy_data.armor_item)
	_equip_from_data(enemy_data.helmet_item)
	_equip_from_data(enemy_data.hands_item)
	_equip_from_data(enemy_data.legs_item)
	_equip_from_data(enemy_data.rig_item)


func _equip_from_data(item: ItemData) -> void:
	if item == null:
		return
	var slot_id := _equipment.find_empty_slot_for(item)
	if slot_id == "":
		push_warning("Enemy: %s 没有可用装备槽，跳过装备" % item.display_name)
		return
	_equipment.equip(slot_id, _make_stack(item))


func _make_stack(item: ItemData) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = item
	stack.count = 1
	var wd := item as WeaponData
	if wd != null:
		var ws := WeaponState.new()
		ws.magazine_ammo = wd.max_ammo
		ws.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
		ws.current_durability = wd.max_durability
		stack.weapon_state = ws
	return stack


func _clone_stack(src: ItemStack) -> ItemStack:
	var dst := ItemStack.new()
	dst.item = src.item
	dst.count = src.count
	if src.weapon_state != null:
		dst.weapon_state = src.weapon_state.copy()
	return dst


func _setup_state_machine() -> void:
	_state_machine.setup(self)
	_state_machine.add_state("idle", EnemyIdleState.new())
	_state_machine.add_state("patrol", EnemyPatrolState.new())
	_state_machine.add_state("chase", EnemyChaseState.new())
	_state_machine.add_state("search", EnemySearchState.new())
	_state_machine.add_state("attack_melee", EnemyMeleeAttackState.new())
	_state_machine.add_state("attack_ranged", EnemyRangedAttackState.new())
	_state_machine.add_state("dead", EnemyDeadState.new())
	_state_machine.change_state("idle")


func _setup_tactics() -> void:
	if _tactics == null:
		return
	var data: EnemyTacticsData = enemy_data.tactics if enemy_data != null else null
	_tactics.setup(data)


func _setup_patrol_points() -> void:
	_patrol_points.clear()
	if is_static_enemy():
		return
	for marker in get_tree().get_nodes_in_group("enemy_patrol"):
		if marker is Node3D:
			_patrol_points.append((marker as Node3D).global_position)
	if not _patrol_points.is_empty():
		# 从离自己最近的点开始，避免刚出生就横穿整张图
		var best := 0
		var best_dist := global_position.distance_to(_patrol_points[0])
		for i in range(1, _patrol_points.size()):
			var d := global_position.distance_to(_patrol_points[i])
			if d < best_dist:
				best_dist = d
				best = i
		_patrol_index = best


# ==================== 每帧 ====================
func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _player == null:
		_player = get_tree().get_first_node_in_group("player")

	if not is_flying_enemy() and not is_on_floor():
		velocity.y -= _gravity * delta

	_tick_timers(delta)
	if _emp_stun_left > 0.0:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	_state_machine.update(delta)
	move_and_slide()


func _tick_timers(delta: float) -> void:
	_emp_stun_left = maxf(_emp_stun_left - delta, 0.0)
	_scream_cd = maxf(_scream_cd - delta, 0.0)
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _has_last_known:
		_last_known_age += delta

	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()


# ==================== 状态机使用的接口 ====================
# 玩家开上帝模式时，敌人完全无视他（不感知、不追、不攻击）
func is_player_god() -> bool:
	return _player != null and _player.has_method("is_god_mode") and _player.is_god_mode()


func force_calm() -> void:
	clear_last_known()
	stop_moving()
	if _state_machine != null:
		_state_machine.change_state("patrol" if has_patrol_points() else "idle")


func has_target_in_sight() -> bool:
	if _is_dead or _player == null or is_player_god():
		return false

	var visible := false
	if _perception != null:
		visible = _perception.can_see_player()
	else:
		visible = get_distance_to_player() <= _data_sight_range()

	if visible:
		set_last_known(_player.global_position)
	return visible


func can_see_player() -> bool:
	if _is_dead or _player == null or is_player_god():
		return false
	if _perception != null:
		return _perception.can_see_player()
	return get_distance_to_player() <= _data_sight_range()


func get_player() -> Node3D:
	return _player


func is_dead() -> bool:
	return _is_dead


# 战斗状态：追击/攻击/搜索都算；用于战斗音乐与后续 AI 导演
func is_in_combat() -> bool:
	if _is_dead or _state_machine == null:
		return false
	return _state_machine.current_state_name() in ["chase", "attack_melee", "attack_ranged", "search"]


func get_distance_to_player() -> float:
	if _player == null:
		return 9999.0
	var to := _player.global_position - global_position
	return Vector2(to.x, to.z).length()


func move_towards_player() -> void:
	if _player == null:
		return
	var target := _player.global_position
	if _tactics != null:
		target = _tactics.get_move_target(target)
	move_to_position(target)


func get_tactical_move_target(default_target: Vector3) -> Vector3:
	if _tactics == null:
		return default_target
	return _tactics.get_move_target(default_target)


func move_away_from_player() -> void:
	if is_static_enemy():
		stop_moving()
		return
	var dir := get_flat_dir_to(_player.global_position if _player != null else global_position)
	var speed := _data_move_speed() * float(_limb_penalties()["move_speed"])
	velocity.x = -dir.x * speed
	velocity.z = -dir.z * speed


# 固定炮塔：不移动；无人机：直线悬浮到目标上方；地面单位：NavMesh
func move_to_position(target: Vector3) -> void:
	if is_static_enemy():
		stop_moving()
		return
	if is_flying_enemy():
		var goal := target + Vector3.UP * maxf(enemy_data.hover_height, 0.3)
		var to_goal := goal - global_position
		var speed := _data_move_speed() * float(_limb_penalties()["move_speed"])
		var flat := Vector3(to_goal.x, 0.0, to_goal.z)
		if flat.length() > 0.01:
			flat = flat.normalized() * speed
		velocity.x = flat.x
		velocity.z = flat.z
		velocity.y = clampf(to_goal.y * 2.0, -speed, speed)
		return

	var next_position := target
	if _agent != null:
		_agent.target_position = target
		var path_position := _agent.get_next_path_position()
		if path_position.distance_to(global_position) > 0.05:
			next_position = path_position

	var dir := get_flat_dir_to(next_position)
	if dir.length() < 0.01:
		dir = get_flat_dir_to(target)
	if dir.length() < 0.01:
		stop_moving()
		return

	var speed := _data_move_speed() * float(_limb_penalties()["move_speed"])
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


func move_to_last_known() -> void:
	if _has_last_known:
		move_to_position(_last_known_position)


func stop_moving() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if is_flying_enemy():
		velocity.y = 0.0


func face_player() -> void:
	if _player != null:
		face_position(_player.global_position)


func face_position(target: Vector3) -> void:
	var dir := get_flat_dir_to(target)
	if dir.length() < 0.01:
		return
	# 本地 -Z 指向目标
	rotation.y = atan2(-dir.x, -dir.z)


func scan(delta: float, speed: float = 1.2) -> void:
	rotation.y += speed * delta


func get_flat_dir_to(target: Vector3) -> Vector3:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.001:
		return Vector3.ZERO
	return to.normalized()


# ==================== 感知 / 记忆 / 巡逻 ====================
func set_last_known(position: Vector3) -> void:
	_last_known_position = position
	_has_last_known = true
	_last_known_age = 0.0


func clear_last_known() -> void:
	_has_last_known = false


func has_last_known() -> bool:
	return _has_last_known


func get_last_known_position() -> Vector3:
	return _last_known_position


func get_distance_to_last_known() -> float:
	if not _has_last_known:
		return 9999.0
	var to := _last_known_position - global_position
	return Vector2(to.x, to.z).length()


func get_sight_range() -> float:
	return _data_sight_range()


func get_sight_angle_deg() -> float:
	return _data_sight_angle()


func get_hearing_range() -> float:
	return _data_hearing_range()


func get_search_duration() -> float:
	return _data_search_duration()


func get_patrol_wait() -> float:
	return _data_patrol_wait()


func has_patrol_points() -> bool:
	return not _patrol_points.is_empty()


func get_next_patrol_point() -> Vector3:
	if _patrol_points.is_empty():
		return global_position
	_patrol_index = (_patrol_index + 1) % _patrol_points.size()
	return _patrol_points[_patrol_index]


# 听到枪声/脚步：记住位置并去查看（不直接知道玩家精确位置）
func _on_noise(noise_position: Vector3, radius: float, kind: String) -> void:
	if _is_dead or is_player_god():
		return
	var hearing := minf(radius, get_hearing_range())
	if global_position.distance_to(noise_position) > hearing:
		return

	set_last_known(noise_position)
	var state := _state_machine.current_state_name()
	if state == "idle" or state == "patrol" or state == "search":
		_state_machine.change_state("chase")


func try_melee_attack() -> void:
	if _attack_cooldown > 0.0 or _player == null:
		return
	if get_distance_to_player() > _data_attack_range() * 1.15:
		return

	_attack_cooldown = _data_attack_interval()
	if _player.has_method("take_damage"):
		_player.take_damage(_data_attack_damage(), _player.global_position + Vector3.UP * 1.0, Vector3.ZERO)


func try_ranged_attack() -> void:
	if _player == null or _reload_timer > 0.0 or _fire_cooldown > 0.0:
		return

	var stack := _equipment.get_weapon_stack()
	if stack == null or not (stack.item is WeaponData):
		return
	var wd := stack.item as WeaponData

	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
		stack.weapon_state.magazine_ammo = wd.max_ammo
		stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)

	if stack.weapon_state.magazine_ammo <= 0:
		_start_reload(wd)
		return

	stack.weapon_state.magazine_ammo -= 1
	_fire_cooldown = _data_fire_interval()
	_play_shoot_sound(wd)
	_flash_muzzle(wd)
	_spawn_enemy_projectile(wd, stack.weapon_state)


# 和玩家共用同一份 WeaponData.shoot_sound；敌人用 3D 空间音源
func _play_shoot_sound(wd: WeaponData) -> void:
	if _shoot_player == null or wd == null or wd.shoot_sound == null:
		return
	_shoot_player.stream = wd.shoot_sound
	_shoot_player.play()


# 敌人枪口火光：和玩家同一套参数，位置在枪口（不挂阴影）
func _flash_muzzle(wd: WeaponData) -> void:
	if wd == null or wd.muzzle_flash_energy <= 0.0:
		return
	if _muzzle_light == null or not is_instance_valid(_muzzle_light):
		_muzzle_light = MuzzleFlashLight.new()
		_muzzle_light.name = "MuzzleFlashLight"
		add_child(_muzzle_light)
	_muzzle_light.global_position = global_position + Vector3.UP * _data_aim_height() - global_transform.basis.z * 0.7
	_muzzle_light.flash(wd.muzzle_flash_energy, wd.muzzle_flash_range, wd.muzzle_flash_color, wd.muzzle_flash_decay)


func _start_reload(wd: WeaponData) -> void:
	_reload_timer = maxf(wd.reload_time * float(_limb_penalties()["reload"]), 0.1)


func _finish_reload() -> void:
	_reload_timer = 0.0
	var stack := _equipment.get_weapon_stack()
	if stack == null or stack.weapon_state == null or not (stack.item is WeaponData):
		return
	stack.weapon_state.magazine_ammo = (stack.item as WeaponData).max_ammo


func _spawn_enemy_projectile(wd: WeaponData, ws: WeaponState) -> void:
	if wd.projectile_scene == null:
		return

	var stats := GunfireService.resolve_ammo(ws.loaded_ammo_id)

	var origin := global_position + Vector3.UP * _data_aim_height() - global_transform.basis.z * 0.6
	var target := _player.global_position + Vector3.UP * 1.0
	var dir := (target - origin).normalized()
	dir = GunfireService.apply_spread(dir, _data_accuracy() * float(_limb_penalties()["spread"]))

	var container := get_tree().get_first_node_in_group("projectiles")
	if container == null:
		container = get_tree().current_scene

	# 敌人的子弹只打玩家(1)和地形(4)，不会打到自己人
	var base_spread := AttachmentService.get_effective_spread(wd, ws)
	var pellets := maxi(int(stats.get("pellets", 1)), 1)
	for i in range(pellets):
		var shot_dir := dir
		if i > 0:
			shot_dir = GunfireService.apply_spread(dir, base_spread)
		GunfireService.spawn_projectile(container, wd.projectile_scene, origin, shot_dir, stats, Vector3.ZERO, true, 5, wd.projectile_visual)


# ==================== 受伤 / 死亡 ====================
func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	_apply_damage(amount, hit_position, hit_direction, "", {})


func take_damage_typed(amount: float, damage_profile: Dictionary, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	_apply_damage(amount, hit_position, hit_direction, "", damage_profile)


# 命中盒传入明确部位（head/thorax/stomach/left_arm...）
func take_damage_part(amount: float, part_id: String, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	_apply_damage(amount, hit_position, hit_direction, part_id, {})


func take_damage_part_typed(amount: float, part_id: String, damage_profile: Dictionary, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	_apply_damage(amount, hit_position, hit_direction, part_id, damage_profile)


func _apply_damage(amount: float, hit_position: Vector3, hit_direction: Vector3, part_id: String, damage_profile: Dictionary) -> void:
	if _is_dead:
		return
	var applied := _health_component.take_damage(amount, hit_position, hit_direction, part_id, damage_profile)
	var actual_part := part_id
	if actual_part == "":
		actual_part = HealthComponent.PART_IDS[_health_component._hit_part(hit_position)]
	if applied > 0.0 and enemy_data != null and enemy_data.is_biological:
		_spawn_blood(actual_part, hit_position, hit_direction)
		_play_hit_scream()
	if applied > 0.0 and not _is_dead:
		EventBus.enemy_hit.emit()
		_flash()
		if _damage_controller != null:
			_damage_controller.apply_from_profile(damage_profile, actual_part)


func apply_emp_stun(duration: float) -> void:
	if _is_dead:
		return
	_emp_stun_left = maxf(_emp_stun_left, duration)
	velocity = Vector3.ZERO
	_flash_emp()


func is_emp_stunned() -> bool:
	return _emp_stun_left > 0.0


func _flash_emp() -> void:
	if _mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.55, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.45, 1.0)
	mat.emission_energy_multiplier = 2.0
	_mesh.material_override = mat
	if _body_sprite != null:
		_body_sprite.modulate = Color(0.45, 0.8, 1.0)
	await get_tree().create_timer(0.12).timeout
	if is_instance_valid(_mesh) and not _is_dead:
		_mesh.material_override = _base_material
	if _body_sprite != null and _body_sprite.visible:
		_body_sprite.modulate = Color.WHITE


func _setup_scream_player() -> void:
	if enemy_data == null or enemy_data.scream_streams.is_empty():
		return
	_scream_player = AudioStreamPlayer3D.new()
	_scream_player.name = "ScreamSound"
	_scream_player.bus = "Master"
	_scream_player.unit_size = 8.0
	_scream_player.max_distance = enemy_data.scream_max_distance
	_scream_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_scream_player.position = Vector3(0, enemy_data.body_height * 0.6, 0)
	add_child(_scream_player)


func _spawn_blood(part_id: String, hit_position: Vector3, hit_direction: Vector3) -> void:
	if enemy_data == null or enemy_data.blood_amount <= 0:
		return
	var count := enemy_data.blood_amount
	if part_id == "head":
		count = int(round(float(count) * 1.6))
	elif part_id in ["left_arm", "right_arm", "left_leg", "right_leg"]:
		count = int(round(float(count) * 0.7))
	var pos := hit_position
	if pos.is_zero_approx():
		pos = global_position + Vector3.UP * maxf(enemy_data.body_height * 0.55, 0.6)
	# 血往攻击来源方向喷（入口喷溅），这样正面射击时能看见
	var dir := -hit_direction
	if dir.length() < 0.01:
		if _player != null:
			dir = (_player.global_position - global_position).normalized()
		else:
			dir = Vector3.FORWARD
	dir = (dir + Vector3.UP * 0.15).normalized()
	var scene := get_tree().current_scene
	if scene == null:
		return
	if get_tree().get_nodes_in_group("blood_fx").size() >= 10:
		return
	var fx := BLOOD_SPRAY_SCENE.instantiate()
	scene.add_child(fx)
	fx.global_position = pos
	if fx.has_method("setup"):
		fx.setup(count, dir, enemy_data.blood_color)


func _play_hit_scream() -> void:
	if enemy_data == null or enemy_data.scream_streams.is_empty():
		return
	if _scream_cd > 0.0:
		return
	if _scream_player == null:
		_setup_scream_player()
	if _scream_player == null:
		return
	var count := enemy_data.scream_streams.size()
	var idx := randi_range(0, count - 1)
	if count > 1 and idx == _last_scream_index:
		idx = (idx + 1) % count
	_last_scream_index = idx
	var stream := enemy_data.scream_streams[idx]
	if stream == null:
		return
	_scream_cd = enemy_data.scream_cooldown * randf_range(0.9, 1.15)
	_scream_player.stream = stream
	var pmin := minf(enemy_data.scream_pitch_min, enemy_data.scream_pitch_max)
	var pmax := maxf(enemy_data.scream_pitch_min, enemy_data.scream_pitch_max)
	_scream_player.pitch_scale = randf_range(pmin, pmax)
	_scream_player.volume_db = enemy_data.scream_volume_db + randf_range(-1.5, 1.5)
	_scream_player.max_distance = enemy_data.scream_max_distance
	_scream_player.play()


func _on_health_changed(current: float, _maximum: float) -> void:
	_health = current


func _on_health_died() -> void:
	_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true

	EventBus.enemy_killed.emit()

	_roll_loot()
	_roll_gear_drop()
	_stop_and_drop_corpse()


# 护甲/头盔/弹挂按概率保留；武器必掉，保证击杀有枪可拿
func _roll_gear_drop() -> void:
	if enemy_data == null or _equipment == null:
		return
	var chance := clampf(enemy_data.equipment_drop_chance, 0.0, 1.0)
	if chance >= 1.0:
		return
	for slot in _equipment.get_slots():
		var stack := _equipment.get_slot_stack(slot.id)
		if stack == null or stack.item is WeaponData:
			continue
		if randf() > chance:
			_equipment.unequip(slot.id)


# 按 EnemyData.loot_table 结算随机掉落，追加到尸体携带物
func _roll_loot() -> void:
	if enemy_data == null or enemy_data.loot_table == null:
		return
	for stack in LootService.roll(enemy_data.loot_table):
		add_loot_stack(stack)


func add_loot_stack(stack: ItemStack) -> void:
	if stack == null or stack.item == null:
		return
	if stack.item.max_stack > 1:
		add_loot_item(stack.item, stack.count)
	else:
		carried_items.append(stack)


func _stop_and_drop_corpse() -> void:
	velocity = Vector3.ZERO
	_state_machine.change_state("dead")
	set_physics_process(false)

	_mesh.rotation_degrees.x = -90
	if _body_sprite != null and _body_sprite.visible:
		# 立绘尸体：放倒并贴近地面
		_body_sprite.rotation_degrees.z = 90.0
		_body_sprite.position = Vector3(0.0, 0.22, 0.0)
		_body_sprite.modulate = Color(0.75, 0.75, 0.75, 1.0)
	if _label != null:
		_label.text = "尸体"

	set_collision_layer_value(2, false)
	set_collision_layer_value(5, true)
	set_collision_mask_value(1, false)
	set_collision_mask_value(3, true)
	if _hitboxes != null:
		for hitbox in _hitboxes.get_children():
			if hitbox is EnemyHitbox:
				(hitbox as EnemyHitbox).collision_layer = 0

	add_to_group("lootable")
	remove_from_group("enemy")


func _flash() -> void:
	if _is_flashing:
		return
	_is_flashing = true
	_mesh.material_override = _flash_material
	var sprite_was := Color.WHITE
	if _body_sprite != null and _body_sprite.visible:
		sprite_was = _body_sprite.modulate
		_body_sprite.modulate = Color(1.0, 0.35, 0.35)
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(_mesh):
		_mesh.material_override = _base_material
	if _body_sprite != null and _body_sprite.visible:
		_body_sprite.modulate = sprite_was
	_is_flashing = false


# ==================== 搜刮接口 ====================
func open_loot() -> void:
	var ui = get_tree().get_first_node_in_group("loot_window")
	if ui and ui.has_method("open_loot"):
		ui.open_loot(self)


# 交互提示用：活着的敌人不提供 E 互动，尸体显示“搜刮”
func get_interact_label() -> String:
	if not _is_dead:
		return ""
	var enemy_name := "尸体"
	if enemy_data != null and enemy_data.display_name != "":
		enemy_name = enemy_data.display_name
	return "搜刮 " + enemy_name


func get_interact_position() -> Vector3:
	return global_position + Vector3.UP * 1.0


func get_loot_items() -> Array[ItemStack]:
	return carried_items


func take_item(index: int, amount: int) -> int:
	if index < 0 or index >= carried_items.size():
		return 0
	var stack := carried_items[index]
	var taken: int = mini(amount, stack.count)
	stack.count -= taken
	if stack.count <= 0:
		carried_items.remove_at(index)
	return taken


func add_loot_item(item_data: ItemData, amount: int) -> int:
	if item_data == null or amount <= 0:
		return 0
	for stack in carried_items:
		if stack.item == item_data:
			stack.count += amount
			return amount
	var new_stack := ItemStack.new()
	new_stack.item = item_data
	new_stack.count = amount
	carried_items.append(new_stack)
	return amount


# 尸体装备栏（供搜刮 UI 显示）
func get_equipment_loot() -> Array:
	var out: Array = []
	if _equipment == null:
		return out
	for slot in _equipment.get_slots():
		var stack := _equipment.get_slot_stack(slot.id)
		if stack != null:
			out.append({
				"slot_id": slot.id,
				"slot_name": slot.display_name,
				"stack": stack,
			})
	return out


func take_equipment_item(slot_id: String) -> ItemStack:
	if _equipment == null:
		return null
	return _equipment.unequip(slot_id)


# 拿起失败时原样放回（背包满了等）
func equip_item_back(slot_id: String, stack: ItemStack) -> void:
	if _equipment != null and stack != null:
		_equipment.equip(slot_id, stack)


func get_display_name() -> String:
	if enemy_data != null and enemy_data.display_name != "":
		return enemy_data.display_name
	return "敌人"


# ==================== 数据兜底 ====================
func is_flying_enemy() -> bool:
	return enemy_data != null and enemy_data.is_flying()


func is_static_enemy() -> bool:
	return enemy_data != null and enemy_data.is_static()


func _data_health() -> float:
	return enemy_data.max_health if enemy_data != null else max_health


func _data_move_speed() -> float:
	return enemy_data.move_speed if enemy_data != null else move_speed


func _data_tint() -> Color:
	return enemy_data.tint_color if enemy_data != null else Color(0.62, 0.18, 0.72, 1)


func _data_sight_range() -> float:
	return enemy_data.sight_range if enemy_data != null else 28.0


func _data_sight_angle() -> float:
	return enemy_data.sight_angle_deg if enemy_data != null else 110.0


func _data_hearing_range() -> float:
	return enemy_data.hearing_range if enemy_data != null else 24.0


func _data_search_duration() -> float:
	return enemy_data.search_duration if enemy_data != null else 5.0


func _data_patrol_wait() -> float:
	return enemy_data.patrol_wait if enemy_data != null else 2.0


func _data_attack_range() -> float:
	return enemy_data.attack_range if enemy_data != null else attack_range


func _data_attack_interval() -> float:
	return enemy_data.attack_interval if enemy_data != null else attack_interval


func _data_attack_damage() -> float:
	return enemy_data.attack_damage if enemy_data != null else damage


func _data_fire_interval() -> float:
	var base := enemy_data.fire_interval if enemy_data != null else 1.1
	return maxf(base * _difficulty().enemy_aim_time_multiplier, 0.15)


func _data_accuracy() -> float:
	var base := enemy_data.accuracy_spread_deg if enemy_data != null else 3.0
	return maxf(base / maxf(_difficulty().enemy_accuracy_multiplier, 0.2), 0.1)


func _difficulty() -> DifficultySettings:
	if GameState.profile == null:
		return DifficultySettings.new()
	return GameState.profile.get_difficulty()


func _limb_penalties() -> Dictionary:
	if _health_component != null and _health_component.has_method("get_limb_penalties"):
		return _health_component.get_limb_penalties()
	return {"move_speed": 1.0, "jump": 1.0, "spread": 1.0, "reload": 1.0, "recoil": 1.0}


func _data_aim_height() -> float:
	return enemy_data.aim_height if enemy_data != null else 1.0


func _flat_dir_to_player() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	return get_flat_dir_to(_player.global_position)
