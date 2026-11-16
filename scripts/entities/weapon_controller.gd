extends Node3D

# ==================== 信号 ====================
signal ammo_changed(current: int, maximum: int)
signal weapon_changed(weapon_name: String)
signal hotkeys_changed

# ==================== 配置 ====================
# 武器槽位：0/1 长枪，2 手枪（标签带 pistol/手枪），3 近战
# 每个槽位放的是一个 ItemStack（包含武器数据和弹匣状态），如果为空则是 null
var _slots: Array[ItemStack] = [null, null, null, null]

# 当前手里拿着第几个槽位的武器
var _current_index: int = -1
var _current_data: WeaponData = null
var _current_state: WeaponState = null

# 状态机
enum State { IDLE, RELOADING }
var _state: State = State.IDLE
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_is_two_stage: bool = false

# 逐发装填
var _per_round_active: bool = false
var _per_round_timer: float = 0.0
var _per_round_total: int = 0
var _per_round_done: int = 0

# ==================== 节点引用 ====================
@onready var _camera: Camera3D = $"../Head/Camera3D"
@onready var _muzzle: Marker3D = $"../Head/Camera3D/MuzzlePoint"
@onready var _shoot_player: AudioStreamPlayer = $ShootPlayer
@onready var _shell_drop_player: AudioStreamPlayer = $ShellDropPlayer
@onready var _reload_player: AudioStreamPlayer = $ReloadPlayer
@onready var _bolt_player: AudioStreamPlayer = $BoltPlayer

var _weapon_view: Node = null
var _projectiles: Node3D = null
var _recoil: Node = null

@export var shell_drop_delay: float = 0.45
@export var shell_drop_delay_variance: float = 0.15

# 移动射击补偿（默认关闭）：
#   0.0 = 子弹只按开火瞬间的准星方向 + 重力飞行，不继承玩家移动速度（推荐/默认）
#   1.0 = 把玩家水平速度叠加到子弹上，横移时会带横向惯性（仅特殊手感需求时开启）
@export_range(0.0, 1.0, 0.05) var inherit_player_velocity: float = 0.0


func _ready() -> void:
	_weapon_view = get_tree().get_first_node_in_group("weapon_view")
	_projectiles = get_tree().get_first_node_in_group("projectiles")
	_recoil = get_node_or_null("../RecoilComponent")

	if _weapon_view == null:
		push_warning("WeaponController: 没找到 weapon_view 组节点")
	if _projectiles == null:
		push_warning("WeaponController: 没找到 projectiles 组节点")
	if _recoil == null:
		push_warning("WeaponController: 没找到 RecoilComponent，后坐力不会生效")
		
	# 从存档中读取玩家的武器配置
	if GameState.profile != null:
		# 克隆存档里的槽位（避免直接修改存档数据，只有撤离成功才该改存档）
		for i in range(mini(_slots.size(), GameState.profile.equipped_weapons.size())):
			var src_stack: ItemStack = GameState.profile.equipped_weapons[i]
			if src_stack != null:
				var new_stack := ItemStack.new()
				new_stack.item = src_stack.item
				new_stack.count = 1
				# 【修复】weapon_state 为空时给个空弹匣，防止空指针
				new_stack.weapon_state = src_stack.weapon_state.copy() if src_stack.weapon_state != null else WeaponState.new()
				_slots[i] = new_stack
	# 如果存档里没配武器（新手状态），给把保底的枪测试用。
	# 【P8】只有“直接 F6 运行地图、没有走基地出击流程（没有快照）”时才发测试武器，
	# 正式出击时武器完全由基地的装备槽决定，避免凭空多出一把枪。
	var has_weapon := false
	for s in _slots:
		if s != null: has_weapon = true

	if not has_weapon and not GameState.has_snapshot():
		print("[武器] 直接运行地图且未装备武器，发放测试手枪")
		var p_weapon: WeaponData = load("res://data/weapons/pistol.tres")
		if p_weapon:
			var p_stack := ItemStack.new()
			p_stack.item = p_weapon
			p_stack.weapon_state = WeaponState.new()
			p_stack.weapon_state.magazine_ammo = p_weapon.max_ammo
			p_stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(p_weapon.caliber)
			_slots[2] = p_stack # 发把手枪在3号槽位
			
	# 延迟一帧切换武器
	call_deferred("_switch_to", 0)
	call_deferred("_switch_to", 2) # 因为0可能为空，尝试切到2
	_ensure_default_hotkeys()


func _process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta

	# 换弹计时；两段式换弹允许切枪，阶段存在 WeaponState 里
	if _state == State.RELOADING:
		_advance_reload(delta)

	# R：换弹。换弹种走 X 弹种 UI。
	if Input.is_action_just_pressed("reload"):
		_try_reload()

	# 换弹中不允许开火
	if _state == State.RELOADING:
		return

	# 只有鼠标捕获状态下才能开火
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _current_data == null:
		return

	# 连发/单发处理（改件可覆盖武器 tres 的 auto_fire）
	if AttachmentService.get_effective_auto_fire(_current_data, _current_state):
		if Input.is_action_pressed("fire"):
			_try_fire()
	else:
		if Input.is_action_just_pressed("fire"):
			_try_fire()


# ==================== 快捷键 ====================
# 1~9、0 共 10 个键；0 用数字 0 表示，-1 表示未绑定。
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var hotkey := _keycode_to_hotkey(key_event.physical_keycode)
	if hotkey < 0:
		hotkey = _keycode_to_hotkey(key_event.keycode)
	if hotkey < 0:
		return
	var quickbar = get_tree().get_first_node_in_group("quick_use_bar")
	if quickbar != null and quickbar.has_method("has_binding_for_key") and quickbar.has_binding_for_key(hotkey):
		return
	var slot := _find_slot_by_hotkey(hotkey)
	if slot >= 0:
		_switch_to(slot)
		get_viewport().set_input_as_handled()


func _keycode_to_hotkey(code: int) -> int:
	match code:
		KEY_1: return 1
		KEY_2: return 2
		KEY_3: return 3
		KEY_4: return 4
		KEY_5: return 5
		KEY_6: return 6
		KEY_7: return 7
		KEY_8: return 8
		KEY_9: return 9
		KEY_0: return 0
	return -1


func _find_slot_by_hotkey(hotkey: int) -> int:
	for i in range(_slots.size()):
		var stack: ItemStack = _slots[i]
		if stack != null and stack.weapon_state != null and stack.weapon_state.hotkey == hotkey:
			return i
	return -1


func get_slot_hotkey(index: int) -> int:
	if index < 0 or index >= _slots.size():
		return -1
	var stack: ItemStack = _slots[index]
	if stack == null or stack.weapon_state == null:
		return -1
	return stack.weapon_state.hotkey


# 给槽位武器绑定快捷键；同一快捷键会从其他武器上移除
func set_slot_hotkey(index: int, hotkey: int) -> void:
	if index < 0 or index >= _slots.size():
		return
	var stack: ItemStack = _slots[index]
	if stack == null:
		return
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
	if hotkey < -1 or hotkey > 9:
		return
	if hotkey >= 0:
		for i in range(_slots.size()):
			if i == index:
				continue
			var other: ItemStack = _slots[i]
			if other != null and other.weapon_state != null and other.weapon_state.hotkey == hotkey:
				other.weapon_state.hotkey = -1
	stack.weapon_state.hotkey = hotkey
	hotkeys_changed.emit()


# 新武器/旧档没有快捷键时，按 1~0 顺序自动分配
func _ensure_default_hotkeys() -> void:
	var used: Dictionary = {}
	var key_order: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]
	for i in range(_slots.size()):
		var stack: ItemStack = _slots[i]
		if stack == null:
			continue
		if stack.weapon_state == null:
			stack.weapon_state = WeaponState.new()
		var hotkey: int = stack.weapon_state.hotkey
		if hotkey < -1 or hotkey > 9 or (hotkey >= 0 and used.has(hotkey)):
			hotkey = -1
		if hotkey < 0:
			# 默认沿用槽位顺序：0->1、1->2、2->3、3->4；被占用再找下一个空键
			var preferred := (i + 1) % 10
			if not used.has(preferred):
				hotkey = preferred
			else:
				for key in key_order:
					if not used.has(key):
						hotkey = key
						break
		stack.weapon_state.hotkey = hotkey
		if hotkey >= 0:
			used[hotkey] = true
	hotkeys_changed.emit()


# ==================== 切换武器 ====================

func _switch_to(index: int) -> void:
	# 边界检查
	if index < 0 or index >= _slots.size():
		return
	# 如果按的是当前拿的枪，就不切了
	if index == _current_index:
		return
		
	# 如果按的槽位是空的，也不切
	var target_stack: ItemStack = _slots[index]
	if target_stack == null:
		return
		
	# 检查槽位类型是否匹配（0/1 长枪，2 手枪，3 近战）
	var target_data := target_stack.item as WeaponData
	if target_data == null:
		return
	if index in [0, 1]:
		if target_data.weapon_class != WeaponData.WeaponClass.LONG:
			print("槽位 ", index, " 只能放长枪！")
			return
	elif index == 2:
		if not target_data.is_pistol():
			print("槽位 2 只能放带手枪标签的武器！")
			return
	elif index == 3:
		if not target_data.is_melee():
			print("槽位 3 只能放近战武器！")
			return
	else:
		return

	if target_stack.weapon_state == null:
		target_stack.weapon_state = WeaponState.new()

	# 两段式换弹：切走前保存当前段剩余时间
	_stash_reload_stage()

	# 逐发装填：切枪直接取消（已装进去的子弹保留）
	_cancel_per_round_reload()

	# 重置状态
	_state = State.IDLE
	_reload_timer = 0.0
	_reload_is_two_stage = false
	_fire_cooldown = 0.0

	_current_index = index
	_current_data = target_data
	_current_state = target_stack.weapon_state

	# 兼容旧档：没有选择弹种时用已装弹/默认弹
	if _current_state.preferred_ammo_id == "":
		_current_state.preferred_ammo_id = _current_state.loaded_ammo_id
	if _current_state.preferred_ammo_id == "":
		_current_state.preferred_ammo_id = ContentRegistry.find_ammo_id_for_caliber(_current_data.caliber)

	# 【新增】如果弹匣里有子弹，但没记录子弹 ID（开局初始化），自动按口径推断
	if _current_state.magazine_ammo > 0 and _current_state.loaded_ammo_id == "":
		_current_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(_current_data.caliber)

	# 通知 HUD 更新名字和弹药（现在的弹药数从 weapon_state 里读）
	weapon_changed.emit(get_current_display_name())
	ammo_changed.emit(_current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_current_data, _current_state))

	# 通知视觉层更换动画
	if _weapon_view != null:
		_weapon_view.set_weapon_frames(_current_data.sprite_frames, _current_data.tint_color, _current_data.is_melee())
		_weapon_view.set_handling(AttachmentService.get_effective_ergonomics(_current_data, _current_state))
		_refresh_attachment_overlay()
		_weapon_view.play_idle()

	# 切回来时继续未完成的两段式换弹
	if _current_state.reload_stage > 0 and _current_data.two_stage_reload:
		_resume_two_stage_reload()
	else:
		_current_state.reload_stage = 0
		_current_state.reload_stage_remaining = 0.0


func get_current_ammo() -> int:
	return _current_state.magazine_ammo if _current_state else 0

func get_current_max_ammo() -> int:
	return AttachmentService.get_effective_mag_capacity(_current_data, _current_state) if _current_data else 0


func get_current_weapon() -> WeaponData:
	return _current_data


func get_current_weapon_state() -> WeaponState:
	return _current_state


func get_current_display_name() -> String:
	if _current_data == null:
		return "空手"
	if _current_state != null and _current_state.custom_name.strip_edges() != "":
		return _current_state.custom_name.strip_edges()
	return _current_data.display_name


# 当前武器口径的备弹总数（不含弹匣内）
func get_current_reserve_ammo() -> int:
	if _current_data == null or _current_data.caliber == "":
		return 0
	var ammo_id := get_selected_ammo_id()
	if ammo_id == "":
		return 0
	return count_inventory_ammo(ammo_id)


# ==================== 弹种 ====================

func get_selected_ammo_id() -> String:
	if _current_state == null or _current_data == null:
		return ""
	var id := _current_state.preferred_ammo_id
	if id == "":
		id = _current_state.loaded_ammo_id
	if id == "":
		id = ContentRegistry.find_ammo_id_for_caliber(_current_data.caliber)
	return id


func get_selected_ammo_name() -> String:
	var ammo := ContentRegistry.get_item(get_selected_ammo_id()) as AmmoData
	return ammo.display_name if ammo != null else ""


func get_compatible_ammo_ids() -> Array[String]:
	if _current_data == null:
		return []
	return ContentRegistry.get_ammo_ids_for_caliber(_current_data.caliber)


func count_inventory_ammo(ammo_id: String) -> int:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return 0
	var total := 0
	for stack in player.inventory.items:
		if stack != null and stack.item != null and stack.item.id == ammo_id:
			total += stack.count
	return total


func get_owned_compatible_ammo_ids() -> Array[String]:
	var out: Array[String] = []
	for id in get_compatible_ammo_ids():
		if count_inventory_ammo(id) > 0:
			out.append(id)
	var current := get_selected_ammo_id()
	if current != "" and not out.has(current):
		out.push_front(current)
	return out


func change_ammo_type(ammo_id: String) -> bool:
	if _current_data == null or _current_state == null or _state == State.RELOADING:
		return false
	var ammo := ContentRegistry.get_item(ammo_id) as AmmoData
	if ammo == null or ammo.caliber != _current_data.caliber:
		return false
	# 已经是当前实际弹种，不重复卸装
	if _current_state.loaded_ammo_id == ammo_id and _current_state.magazine_ammo > 0:
		_current_state.preferred_ammo_id = ammo_id
		return true
	# 新弹种必须有备弹（当前弹匣里的旧弹不算新弹种备弹）
	if _current_state.loaded_ammo_id != ammo_id and count_inventory_ammo(ammo_id) <= 0:
		return false

	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return false

	# 先把旧弹匣里的子弹退回背包；空间不够则取消整个切换
	var old_id := _current_state.loaded_ammo_id
	var old_count := _current_state.magazine_ammo
	if old_count > 0 and old_id != "":
		var old_ammo := ContentRegistry.get_item(old_id) as AmmoData
		if old_ammo == null or not player.inventory.can_add(old_ammo, old_count):
			return false
		if player.inventory.add(old_ammo, old_count) != 0:
			return false

	_current_state.magazine_ammo = 0
	_current_state.loaded_ammo_id = ""
	_current_state.preferred_ammo_id = ammo_id
	# 从背包装填新弹种（消耗新弹，不生成）
	_try_reload()
	ammo_changed.emit(_current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_current_data, _current_state))
	return true


# ==================== 开火 ====================

func _try_fire() -> void:
	if _fire_cooldown > 0.0:
		return
	if _current_data == null:
		return
	# 近战：不消耗子弹，走扇形挥砍
	if _current_data.is_melee():
		_melee_attack()
		return
	# 如果没子弹了，自动尝试换弹
	if _current_state.magazine_ammo <= 0:
		_try_reload()
		return
		
		
	# --- 耐久度消耗占位 ---
	# 目前关闭，以后把注释删掉即可
	# _current_state.current_durability -= _current_data.durability_loss_per_shot
	# if _current_state.current_durability <= 0:
	# 	print("武器损坏！")
	# 	return
	
	
	_fire_cooldown = AttachmentService.get_effective_fire_rate(_current_data, _current_state)
	_current_state.magazine_ammo -= 1 # 扣子弹
	_current_state.current_durability = maxf(
		_current_state.current_durability - maxf(_current_data.durability_loss_per_shot, 0.0), 0.0
	)
	ammo_changed.emit(_current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_current_data, _current_state))

	if _current_data.shoot_sound != null and _shoot_player != null:
		_shoot_player.stream = _current_data.shoot_sound
		_shoot_player.play()
	# 【新增】开火加经验（因为射速快，每次只加 0.5，打一整个弹匣升一级）
	EventBus.skill_exp_gained.emit("shooting", 0.5)
	_award_weapon_tag_exp()
	_schedule_shell_drop()
	_schedule_bolt_action()

	if _weapon_view != null:
		_weapon_view.play_fire()

	_spawn_projectile()

	# 后坐力在子弹生成之后应用：本发子弹按开火瞬间的准星飞，下一发才吃后坐
	_apply_recoil()

	# 枪声会吸引敌人（听觉范围由敌人的 hearing_range 再限制一次）
	var owner_node := get_parent() as Node3D
	if owner_node != null:
		EventBus.noise_emitted.emit(owner_node.global_position, 35.0, "gunshot")


# 近战攻击：相机前方扇形，命中的敌人按近战技能等级加伤
func _melee_attack() -> void:
	if _current_data == null or not _current_data.is_melee():
		return
	_fire_cooldown = maxf(_current_data.fire_rate, 0.1)
	_award_weapon_tag_exp()

	var level := 1
	var player := get_parent()
	var skill_system = player.get_node_or_null("SkillSystem")
	if skill_system != null and skill_system.has_method("get_skill_level"):
		level = int(skill_system.get_skill_level("melee"))
	var damage: float = _current_data.melee_damage * (1.0 + 0.10 * maxi(level - 1, 0))

	var origin: Vector3 = _camera.global_position if _camera != null else player.global_position + Vector3.UP * 1.5
	var forward: Vector3 = -_camera.global_transform.basis.z if _camera != null else -player.global_transform.basis.z
	forward = forward.normalized()
	var half_arc := deg_to_rad(_current_data.melee_arc_deg * 0.5)
	var space := get_world_3d().direct_space_state

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy == null or not is_instance_valid(enemy) or enemy.is_dead():
			continue
		var target: Vector3 = enemy.global_position + Vector3.UP * 1.0
		var to := target - origin
		if to.length() > _current_data.melee_range:
			continue
		if forward.dot(to.normalized()) < cos(half_arc):
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, target, 4)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			continue
		enemy.take_damage(damage, target, forward)
		# 命中音效/红光由 Enemy.take_damage 的 EventBus.enemy_hit 统一处理

	if _weapon_view != null:
		_weapon_view.kick_recoil(3.0)
		if _current_data.sprite_frames != null:
			_weapon_view.play_fire()
	var noise_origin: Vector3 = origin
	var player_3d := player as Node3D
	if player_3d != null:
		noise_origin = player_3d.global_position
	EventBus.noise_emitted.emit(noise_origin, 8.0, "melee")


# 黑肢/受伤惩罚：移动、散布、换弹、后坐
func _limb_penalties() -> Dictionary:
	var body := get_parent()
	if body != null:
		var health = body.get_node_or_null("HealthComponent")
		if health != null and health.has_method("get_limb_penalties"):
			return health.get_limb_penalties()
	return {"move_speed": 1.0, "jump": 1.0, "spread": 1.0, "reload": 1.0, "recoil": 1.0}


# 后坐力：相机（RecoilComponent）与 2D 武器视觉（WeaponView）分开处理
func _apply_recoil() -> void:
	if _current_data == null:
		return
	var limb := _limb_penalties()
	if _recoil != null and _recoil.has_method("apply_recoil_stats"):
		var r := AttachmentService.get_effective_recoil(_current_data, _current_state)
		var ergo := AttachmentService.get_effective_ergonomics(_current_data, _current_state)
		_recoil.apply_recoil_stats(
			r.pitch * float(limb["recoil"]),
			r.yaw * float(limb["recoil"]),
			_current_data.recoil_max_pitch,
			r.recovery,
			ergo
		)
	if _weapon_view != null and _weapon_view.has_method("kick_recoil"):
		_weapon_view.kick_recoil(_current_data.recoil_view_kick * float(limb["recoil"]))


func _schedule_shell_drop() -> void:
	if _shell_drop_player == null or _shell_drop_player.stream == null:
		return
	var delay := shell_drop_delay + randf_range(-shell_drop_delay_variance, shell_drop_delay_variance)
	get_tree().create_timer(delay).timeout.connect(
		func():
			if is_instance_valid(_shell_drop_player):
				_shell_drop_player.play()
	)


func _award_weapon_tag_exp() -> void:
	if _current_data == null:
		return
	var player := get_parent()
	if player == null:
		return
	var skill_system = player.get_node_or_null("SkillSystem")
	if skill_system == null or not skill_system.has_method("add_weapon_tag_exp"):
		return
	for tag in AttachmentService.get_effective_tags(_current_data, _current_state):
		skill_system.add_weapon_tag_exp(
			tag,
			_current_data.skill_exp_per_shot,
			AttachmentService.get_tag_exp_multiplier(_current_data, _current_state, tag)
		)


# 配件安装/卸载后由改装面板调用：刷新手感、美术覆盖层和 HUD 弹匣
func on_attachments_changed() -> void:
	if _current_data == null or _current_state == null:
		return
	if _weapon_view != null and _weapon_view.has_method("set_handling"):
		_weapon_view.set_handling(AttachmentService.get_effective_ergonomics(_current_data, _current_state))
	_refresh_attachment_overlay()
	ammo_changed.emit(
		_current_state.magazine_ammo,
		AttachmentService.get_effective_mag_capacity(_current_data, _current_state)
	)


func _refresh_attachment_overlay() -> void:
	if _weapon_view == null or _current_data == null:
		return
	var visuals: Array[AttachmentVisualData] = []
	for att in AttachmentService.get_installed(_current_state):
		var visual := att.get_visual_for_weapon(_current_data.id)
		if visual != null:
			visuals.append(visual)
	if _weapon_view.has_method("set_attachment_visuals"):
		_weapon_view.set_attachment_visuals(visuals)
	elif _weapon_view.has_method("set_attachment_overlay"):
		# 兼容旧 WeaponView：只显示第一张静态图
		_weapon_view.set_attachment_overlay(visuals[0].texture if not visuals.is_empty() else null)


func _play_reload_sound() -> void:
	if _reload_player == null or _current_data == null or _current_data.reload_sound == null:
		return
	_reload_player.stream = _current_data.reload_sound
	_reload_player.play()


# 栓动武器：开火后短暂延迟再拉栓
func _schedule_bolt_action() -> void:
	if _current_data == null or not _current_data.bolt_action or _current_data.bolt_sound == null:
		return
	var sound := _current_data.bolt_sound
	get_tree().create_timer(0.28).timeout.connect(
		func():
			if is_instance_valid(_bolt_player) and sound != null:
				_bolt_player.stream = sound
				_bolt_player.play()
	)



func _spawn_projectile() -> void:
	if _current_data == null or _current_data.projectile_scene == null:
		return
		
	# 检查容器是否有效
	if not is_instance_valid(_projectiles):
		_projectiles = get_tree().get_first_node_in_group("projectiles")
		if _projectiles == null:
			return

	# 获取准星射出的基准方向
	var base_dir := -_camera.global_transform.basis.z

	# 移动射击补偿：把玩家的水平速度叠进子弹，屏幕上就不会出现“子弹被甩在准星后面”的横向拖影
	var shooter_velocity := Vector3.ZERO
	var body := get_parent()
	if body is CharacterBody3D and inherit_player_velocity > 0.0:
		shooter_velocity = (body as CharacterBody3D).velocity * inherit_player_velocity
		shooter_velocity.y = 0.0

	# 从玩家背包中提取当前装填的子弹数据（找不到用默认值）
	var stats := GunfireService.resolve_ammo(_current_state.loaded_ammo_id)

	# 循环生成弹丸：弹丸数由弹药决定（霰弹 8 颗，普通弹 1 颗）
	var spread_mult := float(_limb_penalties()["spread"]) * _encumbrance_spread_multiplier()
	var durability_spread := 1.0
	if _current_state != null:
		durability_spread = _current_data.get_durability_spread_multiplier(_current_state.current_durability)
	var pellets := maxi(int(stats.get("pellets", 1)), 1)
	for i in range(pellets):
		var dir := GunfireService.apply_spread(base_dir, _current_data.spread_angle * spread_mult * durability_spread)
		GunfireService.spawn_projectile(
			_projectiles,
			_current_data.projectile_scene,
			_camera.global_position,
			dir,
			stats,
			shooter_velocity,
			false,
			0,
			_current_data.projectile_visual,
		)






# ==================== 换弹 ====================
# 尝试换弹
func _try_reload() -> void:
	if _state == State.RELOADING:
		return
	if _current_data == null:
		return
	var capacity := AttachmentService.get_effective_mag_capacity(_current_data, _current_state)
	if _current_state.magazine_ammo >= capacity:
		return
		
	# 计算需要几发子弹
	var needed := capacity - _current_state.magazine_ammo
	
	# 检查玩家背包里有没有对应的弹药
	var player := get_parent()
	if not player.inventory:
		return
		
	# 当前选择弹种；没货时回退到同口径默认弹
	var ammo_id: String = get_selected_ammo_id()
	if ammo_id == "" or count_inventory_ammo(ammo_id) <= 0:
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_current_data.caliber)

	if ammo_id == "":
		print("未知口径，无法换弹")
		return
		
	# 统计背包里有多少发
	var available_ammo := count_inventory_ammo(ammo_id)
			
	if available_ammo <= 0:
		print("没子弹了！")
		return
		
	# 记录这次能填多少
	var reload_amount: int = mini(needed, available_ammo)
	var was_empty := _current_state.magazine_ammo <= 0

	# 逐发装填：弹匣高于阈值时一发一发压，低于阈值走一次多装
	if _should_load_per_round(reload_amount):
		_start_per_round_reload(ammo_id)
		return

	# 扣子弹
	if player.inventory.remove_item(ammo_id, reload_amount):
		# 弹匣先补上；换弹动画/阶段只是表现与状态
		_current_state.magazine_ammo += reload_amount
		_current_state.loaded_ammo_id = ammo_id
		
		if _current_data.two_stage_reload:
			_start_two_stage_reload()
		else:
			_state = State.RELOADING
			_reload_is_two_stage = false
			var reload_time := _current_data.reload_time * float(_limb_penalties()["reload"])
			_reload_timer = reload_time
			_current_state.reload_stage = 0
			_current_state.reload_stage_remaining = 0.0
			var anim: StringName = _current_data.reload_empty_animation if was_empty else _current_data.reload_tactical_animation
			if _weapon_view != null:
				_weapon_view.play_reload(reload_time, anim)
			_play_reload_sound()
	else:
		print("扣除子弹失败！")


func _stage_one_time() -> float:
	var total := maxf(_current_data.reload_time * float(_limb_penalties()["reload"]), 0.1)
	return maxf(0.05, total * clampf(_current_data.reload_stage_split, 0.1, 0.9))


func _stage_two_time() -> float:
	var total := maxf(_current_data.reload_time * float(_limb_penalties()["reload"]), 0.1)
	return maxf(0.05, total - _stage_one_time())


# ==================== 逐发装填 ====================
# 弹匣 >= bulk_reload_below 时逐发装填；低于阈值则一次装多枚
func _should_load_per_round(reload_amount: int) -> bool:
	if _current_data == null or _current_state == null:
		return false
	if not _current_data.per_round_reload or reload_amount <= 1:
		return false
	var threshold := _current_data.bulk_reload_below
	if threshold <= 0:
		return true
	return _current_state.magazine_ammo >= threshold


func _per_round_step_time() -> float:
	var t := _current_data.per_round_load_time * float(_limb_penalties()["reload"])
	return maxf(0.05, t)


func _start_per_round_reload(ammo_id: String) -> void:
	_state = State.RELOADING
	_reload_is_two_stage = false
	_per_round_active = true
	_current_state.loaded_ammo_id = _current_state.loaded_ammo_id if _current_state.loaded_ammo_id != "" else ammo_id
	_current_state.preferred_ammo_id = ammo_id
	var capacity := AttachmentService.get_effective_mag_capacity(_current_data, _current_state)
	_per_round_total = mini(capacity - _current_state.magazine_ammo, count_inventory_ammo(ammo_id))
	_per_round_done = 0
	_per_round_timer = _per_round_step_time()
	_current_state.reload_stage = 0
	_current_state.reload_stage_remaining = 0.0
	if _weapon_view != null:
		_weapon_view.play_reload(_per_round_step_time(), _current_data.per_round_animation)
	_play_per_round_sound()


func _play_per_round_sound() -> void:
	var sound := _current_data.per_round_sound
	if sound == null:
		sound = _current_data.reload_sound
	if sound != null and _reload_player != null:
		_reload_player.stream = sound
		_reload_player.play()


# 装一发：扣 1 发备弹、弹匣 +1
func _load_one_round() -> bool:
	if _current_data == null or _current_state == null:
		return false
	var ammo_id := _current_state.preferred_ammo_id
	if ammo_id == "":
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_current_data.caliber)
	var player := get_parent()
	if player == null or player.inventory == null:
		return false
	if ammo_id == "" or not player.inventory.remove_item(ammo_id, 1):
		return false
	_current_state.magazine_ammo += 1
	if _current_state.loaded_ammo_id == "":
		_current_state.loaded_ammo_id = ammo_id
	_per_round_done += 1
	ammo_changed.emit(_current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_current_data, _current_state))
	return true


func _advance_per_round(delta: float) -> void:
	_per_round_timer -= delta
	if _per_round_timer > 0.0:
		return
	if not _load_one_round():
		_finish_reload()
		return
	var capacity := AttachmentService.get_effective_mag_capacity(_current_data, _current_state)
	var ammo_id := _current_state.preferred_ammo_id
	var reserve := count_inventory_ammo(ammo_id) if ammo_id != "" else 0
	if _current_state.magazine_ammo >= capacity or reserve <= 0 or _per_round_done >= _per_round_total:
		_finish_reload()
		return
	_per_round_timer = _per_round_step_time()
	if _weapon_view != null:
		_weapon_view.play_reload(_per_round_step_time(), _current_data.per_round_animation)
	_play_per_round_sound()


func _cancel_per_round_reload() -> void:
	if not _per_round_active:
		return
	_per_round_active = false
	_per_round_timer = 0.0
	_per_round_total = 0
	_per_round_done = 0
	_state = State.IDLE


func is_per_round_reloading() -> bool:
	return _per_round_active and _state == State.RELOADING


func _start_two_stage_reload() -> void:
	_state = State.RELOADING
	_reload_is_two_stage = true
	_current_state.reload_stage = 1
	var t := _stage_one_time()
	_current_state.reload_stage_remaining = t
	_reload_timer = t
	if _weapon_view != null:
		_weapon_view.play_reload(t, _current_data.reload_stage_1_animation)
	_play_reload_sound()


func _start_reload_stage_two() -> void:
	if _current_data == null or _current_state == null:
		return
	_state = State.RELOADING
	_reload_is_two_stage = true
	_current_state.reload_stage = 2
	var t := _stage_two_time()
	_current_state.reload_stage_remaining = t
	_reload_timer = t
	if _weapon_view != null:
		_weapon_view.play_reload(t, _current_data.reload_stage_2_animation)


func _resume_two_stage_reload() -> void:
	if _current_state == null or _current_state.reload_stage <= 0:
		return
	_state = State.RELOADING
	_reload_is_two_stage = true
	var stage := _current_state.reload_stage
	var remaining := _current_state.reload_stage_remaining
	if remaining <= 0.0:
		remaining = _stage_one_time() if stage == 1 else _stage_two_time()
	_reload_timer = remaining
	var anim: StringName = _current_data.reload_stage_1_animation if stage == 1 else _current_data.reload_stage_2_animation
	if _weapon_view != null:
		_weapon_view.play_reload(remaining, anim)


func _stash_reload_stage() -> void:
	if _state == State.RELOADING and _reload_is_two_stage and _current_state != null:
		_current_state.reload_stage_remaining = maxf(_reload_timer, 0.0)


# ==================== 换弹进度（给 HUD 读条用）====================
func is_reloading() -> bool:
	return _state == State.RELOADING


# active / two_stage / stage / stage_progress / overall / split
func get_reload_progress() -> Dictionary:
	if _current_data == null or _state != State.RELOADING:
		return {"active": false, "mode": "none", "two_stage": false, "stage": 0,
			"stage_progress": 0.0, "overall": 0.0, "split": 0.5,
			"rounds_total": 0, "rounds_done": 0}
	if _per_round_active:
		var step := _per_round_step_time()
		var step_progress := clampf(1.0 - _per_round_timer / maxf(step, 0.01), 0.0, 1.0)
		var done := float(_per_round_done)
		var total_rounds := maxi(_per_round_total, 1)
		return {
			"active": true, "mode": "per_round", "two_stage": false, "stage": 0,
			"stage_progress": step_progress,
			"overall": clampf((done + step_progress) / float(total_rounds), 0.0, 1.0),
			"split": 1.0,
			"rounds_total": total_rounds, "rounds_done": _per_round_done,
		}
	var total := maxf(_current_data.reload_time * float(_limb_penalties()["reload"]), 0.05)
	if not _reload_is_two_stage:
		return {
			"active": true, "mode": "single", "two_stage": false, "stage": 0,
			"stage_progress": clampf(1.0 - _reload_timer / total, 0.0, 1.0),
			"overall": clampf(1.0 - _reload_timer / total, 0.0, 1.0),
			"split": 1.0, "rounds_total": 0, "rounds_done": 0,
		}
	var s1 := _stage_one_time()
	var s2 := _stage_two_time()
	var stage := clampi(_current_state.reload_stage, 1, 2) if _current_state != null else 1
	var stage_total := s1 if stage == 1 else s2
	var stage_progress := clampf(1.0 - _reload_timer / maxf(stage_total, 0.01), 0.0, 1.0)
	var elapsed_before := 0.0 if stage == 1 else s1
	var overall := clampf((elapsed_before + stage_total * stage_progress) / total, 0.0, 1.0)
	return {
		"active": true, "mode": "two_stage", "two_stage": true, "stage": stage,
		"stage_progress": stage_progress, "overall": overall,
		"split": clampf(s1 / total, 0.05, 0.95),
		"rounds_total": 0, "rounds_done": 0,
	}


func _advance_reload(delta: float) -> void:
	if _state != State.RELOADING:
		return
	if _per_round_active:
		_advance_per_round(delta)
		return
	_reload_timer -= delta
	if _current_state != null and _reload_is_two_stage:
		_current_state.reload_stage_remaining = maxf(_reload_timer, 0.0)
	if _reload_timer > 0.0:
		return
	if _reload_is_two_stage and _current_state != null and _current_state.reload_stage == 1:
		_start_reload_stage_two()
	else:
		_finish_reload()


# 换弹完成
func _finish_reload() -> void:
	_state = State.IDLE
	_reload_is_two_stage = false
	_per_round_active = false
	_per_round_timer = 0.0
	_per_round_total = 0
	_per_round_done = 0
	if _current_state != null:
		_current_state.reload_stage = 0
		_current_state.reload_stage_remaining = 0.0
	# 上面的 _try_reload 已经把子弹加过了，这里只需要更新 UI
	ammo_changed.emit(_current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_current_data, _current_state))
	
	# 【新增】换弹完成加经验
	EventBus.skill_exp_gained.emit("reloading", 5.0)
# ==================== 交互：丢弃 ====================

func drop_current_weapon() -> void:
	if _current_index == -1 or _current_data == null:
		return # 手里没枪，丢个空气
		
	# 1. 获取当前的物品堆
	var stack_to_drop: ItemStack = _slots[_current_index]
	if stack_to_drop == null:
		return
		
	# 2. 在玩家前方生成掉落物
	var pickup_scene := load("res://scenes/entities/pickup_item.tscn")
	if pickup_scene == null:
		push_error("找不到 pickup_item.tscn")
		return
		
	var drop_node := pickup_scene.instantiate() as PickupItem
	get_tree().current_scene.add_child(drop_node)
	
	# 位置在玩家前方 1 米
	drop_node.global_position = get_parent().global_position + -_camera.global_transform.basis.z * 1.0 + Vector3.UP * 1.0
	drop_node.setup(stack_to_drop)
	
	# 3. 清空槽位
	_slots[_current_index] = null
	
	# 4. 更新视觉和UI
	_weapon_view.set_weapon_frames(null, Color.WHITE) # 清空武器视图
	_current_data = null
	_current_state = null
	_current_index = -1
	ammo_changed.emit(0, 0)
	weapon_changed.emit("空手")
	
	# 自动切到下一个有枪的槽位（如果还有的话）
	for i in range(_slots.size()):
		if _slots[i] != null:
			_switch_to(i)
			break
	_ensure_default_hotkeys()

# ==================== 交互：拾取武器 ====================

# 根据武器类型/标签找槽位。allow_replace=false 时只找空槽。
func _target_slot_for(w_data: WeaponData, allow_replace: bool) -> int:
	if w_data == null:
		return -1
	if w_data.is_melee():
		if _slots[3] == null:
			return 3
		return 3 if allow_replace else -1
	if w_data.is_pistol():
		if _slots[2] == null:
			return 2
		return 2 if allow_replace else -1
	if w_data.weapon_class == WeaponData.WeaponClass.LONG:
		if _slots[0] == null:
			return 0
		if _slots[1] == null:
			return 1
		if allow_replace:
			return _current_index if _current_index in [0, 1] else 0
	return -1


# 外部（Player）尝试把捡到的武器塞给我们
func try_pickup_weapon(stack: ItemStack) -> bool:
	if not (stack.item is WeaponData):
		return false
		
	var w_data := stack.item as WeaponData
	var target_slot := _target_slot_for(w_data, false)
	if target_slot == -1:
		print("槽位已满，无法拾取该武器！")
		return false
		
	# 放入槽位
	_slots[target_slot] = stack
	print("成功拾取武器：", w_data.display_name)
	
	# 如果当前是空手，捡起来直接自动拿在手里
	if _current_index == -1:
		_switch_to(target_slot)
	_ensure_default_hotkeys()
		
	return true
# ==================== 装备与卸下 ====================

# 从背包中装备一把武器
func equip_from_backpack(stack: ItemStack) -> bool:
	if not (stack.item is WeaponData):
		return false
		
	var w_data := stack.item as WeaponData
	if stack.weapon_state == null:
		stack.weapon_state = WeaponState.new()
		stack.weapon_state.magazine_ammo = w_data.max_ammo
		stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(w_data.caliber)
		stack.weapon_state.current_durability = w_data.max_durability
	var target_slot := _target_slot_for(w_data, false)
	
	# 如果槽位满了，把原来槽位的武器卸下放回背包
	if target_slot == -1:
		target_slot = _target_slot_for(w_data, true)
		if target_slot == -1:
			return false
		var old_stack: ItemStack = _slots[target_slot]
		if old_stack != null:
			var player := get_parent()
			if player.inventory.add(old_stack.item, 1, old_stack.weapon_state) != 0:
				print("背包满了，无法替换武器！")
				return false # 背包满了，无法替换
				
	# 把新武器放进槽位
	_slots[target_slot] = stack
	print("装备武器到槽位: ", target_slot)
	
	# 如果当前手里是空手，就直接拿在手里
	if _current_index == -1:
		_switch_to(target_slot)
	elif _current_index == target_slot:
		# 如果正好替换的是手里的武器，刷新当前状态
		_switch_to(-1) # 强制重置
		_switch_to(target_slot)
	_ensure_default_hotkeys()
		
	return true

# 把当前手里的武器卸下到背包
func unequip_current_to_backpack() -> bool:
	return unequip_slot_to_backpack(_current_index)


# 卸下指定槽位到背包（右键菜单/UI 用）
func unequip_slot_to_backpack(index: int) -> bool:
	if index < 0 or index >= _slots.size() or _slots[index] == null:
		return false

	var stack: ItemStack = _slots[index]
	var player := get_parent()
	if player.inventory.add(stack.item, 1, stack.weapon_state) != 0:
		print("背包满了，无法卸下！")
		return false

	take_slot(index)
	return true


# 直接从槽位取走（丢弃/转移用，不经过背包）
func take_slot(index: int) -> ItemStack:
	if index < 0 or index >= _slots.size():
		return null
	var stack: ItemStack = _slots[index]
	if stack == null:
		return null

	_slots[index] = null
	if _current_index == index:
		_current_data = null
		_current_state = null
		_current_index = -1
		_weapon_view.set_weapon_frames(null, Color.WHITE)
		ammo_changed.emit(0, 0)
		weapon_changed.emit("空手")

		# 尝试切到下一把枪
		for i in range(_slots.size()):
			if _slots[i] != null:
				_switch_to(i)
				break
	else:
		weapon_changed.emit(get_current_display_name())
	_ensure_default_hotkeys()

	return stack


# 穿着累赘放大散布（最多 ×1.6）
func _encumbrance_spread_multiplier() -> float:
	var body := get_parent()
	if body == null:
		return 1.0
	var equipment := body.get_node_or_null("EquipmentComponent")
	if equipment == null or not equipment.has_method("get_encumbrance_penalty"):
		return 1.0
	return 1.0 + float(equipment.get_encumbrance_penalty()) * 1.2