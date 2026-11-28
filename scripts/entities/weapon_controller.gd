extends Node3D

# ==================== 信号 ====================
signal ammo_changed(current: int, maximum: int)
signal weapon_changed(weapon_name: String)
signal hotkeys_changed
signal aim_changed(active: bool)
signal fire_mode_changed(mode: int)

# ==================== 配置 ====================
# 武器槽位：0/1 长枪，2 手枪（标签带 pistol/手枪），3 近战
# 槽位数据在 WeaponLoadout；这里保留同名转发，兼容测试和旧调用。
var _loadout: WeaponLoadout = null
var _throwable_hand: ThrowableHandController = null

var _slots: Array[ItemStack]:
	get:
		return _loadout.slots if _loadout != null else []

# 当前手里拿着第几个槽位的武器
var _current_index: int:
	get:
		return _loadout.current_index if _loadout != null else -1
	set(value):
		if _loadout != null:
			_loadout.current_index = value

var _current_data: WeaponData = null
var _current_state: WeaponState = null

# 状态机
enum State { IDLE, RELOADING }
var _reload_coordinator: WeaponReloadCoordinator = null
var _state: int:
	get:
		return _reload_coordinator.state if _reload_coordinator != null else 0
	set(value):
		if _reload_coordinator != null:
			_reload_coordinator.state = value
var _fire_cooldown: float = 0.0
var _reload_timer: float:
	get:
		return _reload_coordinator.timer if _reload_coordinator != null else 0.0
	set(value):
		if _reload_coordinator != null:
			_reload_coordinator.timer = value
var _reload_is_two_stage: bool:
	get:
		return _reload_coordinator.two_stage if _reload_coordinator != null else false
	set(value):
		if _reload_coordinator != null:
			_reload_coordinator.two_stage = value

# 逐发装填
var _per_round_control: WeaponPerRoundControl = null
var _reload_control: WeaponReloadControl = null
var _fire_control: WeaponFireControl = null
var _aim_control: WeaponAimControl = null
var _context: WeaponContext = null
var _feedback: WeaponFeedback = null
var _attachment_view: WeaponAttachmentView = null
var _activation: WeaponActivation = null
var _ammo_control: WeaponAmmoControl = null
var _input_control: WeaponInputControl = null

# 右键瞄准：状态在 WeaponAimControl，这里只做转发（兼容测试/旧代码）
var _aiming: bool:
	get:
		return _aim_control != null and _aim_control.is_aiming()
	set(value):
		if _aim_control != null:
			_aim_control.set_aiming(value)

var _base_fov: float:
	get:
		return _aim_control.base_fov() if _aim_control != null else 75.0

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
	_throwable_hand = get_parent().get_node_or_null("ThrowableHandController") as ThrowableHandController
	if _throwable_hand == null:
		_throwable_hand = get_tree().get_first_node_in_group("throwable_hand_controller") as ThrowableHandController
	if _throwable_hand != null and not _throwable_hand.held_changed.is_connected(_on_throwable_held_changed):
		_throwable_hand.held_changed.connect(_on_throwable_held_changed)

	# 共享上下文：组件只依赖它，不再反向读控制器字段
	_context = WeaponContext.new()
	_context.owner_body = get_parent() as Node3D
	_context.camera = _camera
	_context.muzzle = _muzzle
	_context.weapon_view = _weapon_view
	_context.projectiles = _projectiles
	_context.recoil = _recoil
	_context.shoot_player = _shoot_player
	_context.shell_drop_player = _shell_drop_player
	_context.reload_player = _reload_player
	_context.bolt_player = _bolt_player

	_loadout = WeaponLoadout.new()
	_loadout.name = "Loadout"
	add_child(_loadout)
	_loadout.setup(self, _context)
	_loadout.hotkeys_changed.connect(_on_loadout_hotkeys_changed)

	_aim_control = WeaponAimControl.new()
	_aim_control.name = "AimControl"
	add_child(_aim_control)
	_aim_control.setup(self, _context)
	_aim_control.aim_changed.connect(_on_aim_control_aim_changed)

	_reload_coordinator = WeaponReloadCoordinator.new()
	_reload_coordinator.name = "ReloadCoordinator"
	add_child(_reload_coordinator)
	_reload_coordinator.setup(self, _context)
	_reload_control = _reload_coordinator.reload_control
	_per_round_control = _reload_coordinator.per_round_control

	_fire_control = WeaponFireControl.new()
	_fire_control.name = "FireControl"
	add_child(_fire_control)

	_feedback = WeaponFeedback.new()
	_feedback.name = "Feedback"
	add_child(_feedback)
	_feedback.setup(self, _context)
	_fire_control.setup(self, _context, _feedback)

	_attachment_view = WeaponAttachmentView.new()
	_attachment_view.name = "AttachmentView"
	add_child(_attachment_view)
	_attachment_view.setup(self, _context)

	_activation = WeaponActivation.new()
	_activation.name = "Activation"
	add_child(_activation)
	_activation.setup(self, _context)

	_ammo_control = WeaponAmmoControl.new()
	_ammo_control.name = "AmmoControl"
	add_child(_ammo_control)
	_ammo_control.setup(self, _context)

	_input_control = WeaponInputControl.new()
	_input_control.name = "InputControl"
	add_child(_input_control)
	_input_control.setup(self)

	if _weapon_view == null:
		push_warning("WeaponController: 没找到 weapon_view 组节点")
	if _projectiles == null:
		push_warning("WeaponController: 没找到 projectiles 组节点")
	if _recoil == null:
		push_warning("WeaponController: 没找到 RecoilComponent，后坐力不会生效")
		
	# 从存档克隆武器槽；只有直接 F6 跑地图（没有快照）时才发测试手枪
	_loadout.bootstrap_from_profile(GameState.profile, not GameState.has_snapshot())

	# 延迟一帧切换武器
	call_deferred("_switch_to", 0)
	call_deferred("_switch_to", 2) # 因为0可能为空，尝试切到2
	_ensure_default_hotkeys()


func _process(delta: float) -> void:
	if _input_control != null:
		_input_control.tick(delta)


# ==================== 右键瞄准（转发 WeaponAimControl）====================
func is_aiming() -> bool:
	return _aim_control != null and _aim_control.is_aiming()


func get_base_fov() -> float:
	return _aim_control.base_fov() if _aim_control != null else 75.0


# 当前武器瞄准时应达到的 FOV（近战/空手 = 基础 FOV；倍镜可覆盖）
func get_aim_target_fov() -> float:
	return _aim_control.target_fov() if _aim_control != null else get_base_fov()


func _update_aiming(delta: float) -> void:
	if _aim_control != null:
		_aim_control.tick(delta)


# 右键“切换”模式：进/出瞄准。输入和测试都走这里。
func toggle_aim() -> void:
	if _aim_control != null:
		_aim_control.toggle_aim()


# 瞄准是否被环境挡住：没枪/近战/界面打开/鼠标没捕获
func _aim_blocked() -> bool:
	return _aim_control == null or _aim_control._blocked()


func set_aiming(active: bool) -> void:
	if _aim_control != null:
		_aim_control.set_aiming(active)


func _sync_aim_to_view() -> void:
	if _aim_control != null:
		_aim_control.sync_to_view()


func _update_aim_fov(delta: float) -> void:
	if _aim_control != null:
		_aim_control.update_fov(delta)


func _on_aim_control_aim_changed(active: bool) -> void:
	aim_changed.emit(active)


# ==================== 快捷键（转发 WeaponInputControl）====================
# 1~9、0 共 10 个键；0 用数字 0 表示，-1 表示未绑定。
func _unhandled_input(event: InputEvent) -> void:
	if _input_control != null:
		_input_control.handle_key(event)


func _keycode_to_hotkey(code: int) -> int:
	return _input_control.keycode_to_hotkey(code) if _input_control != null else -1


func _find_slot_by_hotkey(hotkey: int) -> int:
	return _loadout.find_slot_by_hotkey(hotkey) if _loadout != null else -1


func get_slot_hotkey(index: int) -> int:
	return _loadout.get_slot_hotkey(index) if _loadout != null else -1


# 给槽位武器绑定快捷键；同一快捷键会从其他武器上移除
func set_slot_hotkey(index: int, hotkey: int) -> void:
	if _loadout != null:
		_loadout.set_slot_hotkey(index, hotkey)


# 新武器/旧档没有快捷键时，按 1~0 顺序自动分配
func _ensure_default_hotkeys() -> void:
	if _loadout != null:
		_loadout.ensure_default_hotkeys()


func _on_loadout_hotkeys_changed() -> void:
	hotkeys_changed.emit()


# ==================== 切换武器 ====================

func _switch_to(index: int) -> void:
	if _throwable_hand != null:
		_throwable_hand.release()
	# -1 = 强制清空当前武器，用于“替换掉手里这把枪”时重新初始化
	if index == -1:
		if _reload_player != null:
			_reload_player.stop()
		_cancel_per_round_reload()
		_state = State.IDLE
		_reload_timer = 0.0
		_reload_is_two_stage = false
		_fire_cooldown = 0.0
		_current_index = -1
		_current_data = null
		_current_state = null
		if _context != null:
			_context.clear_weapon()
		return
	# 校验槽位类型、空槽、重复切枪，并由 Loadout 记录 current_index
	var target_stack: ItemStack = _loadout.activate(index) if _loadout != null else null
	if target_stack == null:
		return

	# 切枪立即停掉换弹音效
	if _reload_player != null:
		_reload_player.stop()

	# 两段式换弹：切走前保存当前段剩余时间
	_stash_reload_stage()

	# 单段换弹切走 = 取消（不补弹），清掉待补弹记录
	if _state == State.RELOADING and not _reload_is_two_stage and _current_state != null:
		_clear_pending_reload()

	# 逐发装填：切枪直接取消（已装进去的子弹保留）
	_cancel_per_round_reload()

	# 重置状态
	_state = State.IDLE
	_reload_timer = 0.0
	_reload_is_two_stage = false
	_fire_cooldown = 0.0

	_current_index = index
	_activation.activate(target_stack)


func get_current_ammo() -> int:
	return _current_state.magazine_ammo if _current_state else 0

func get_current_max_ammo() -> int:
	return AttachmentService.get_effective_mag_capacity(_current_data, _current_state) if _current_data else 0


func refresh_skill_handling() -> void:
	if _weapon_view == null or _context == null or _current_data == null or _current_state == null:
		return
	var mods := SkillEffectService.weapon_modifiers(_current_data, _current_state, _context.owner_body)
	var sway_mult := float(mods.get("totals", {}).get("sway", 1.0))
	_weapon_view.set_handling(
		AttachmentService.get_effective_ergonomics(_current_data, _current_state),
		sway_mult
	)


func has_held_throwable() -> bool:
	return _throwable_hand != null and _throwable_hand.is_holding()


func throw_held_throwable() -> String:
	if _throwable_hand == null:
		return ""
	var message := _throwable_hand.throw_held()
	if message != "":
		GameLog.add("[投掷] " + message)
	return message


func _on_throwable_held_changed(stack: ItemStack) -> void:
	if _weapon_view != null:
		_weapon_view.visible = stack == null


func get_current_weapon() -> WeaponData:
	return _current_data


func get_current_weapon_state() -> WeaponState:
	return _current_state


# 当前武器有效散布（武器基础 + 配件修正，不含移动/耐久/瞄准等临时倍率）
func get_current_spread_angle() -> float:
	if _current_data == null:
		return 0.0
	return AttachmentService.get_effective_spread(_current_data, _current_state) * TurnService.get_effect_multiplier("spread_mult")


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


# ==================== 弹种（转发 WeaponAmmoControl）====================
func get_selected_ammo_id() -> String:
	return _ammo_control.selected_ammo_id() if _ammo_control != null else ""


func get_selected_ammo_name() -> String:
	return _ammo_control.selected_ammo_name() if _ammo_control != null else ""


func get_compatible_ammo_ids() -> Array[String]:
	return _ammo_control.compatible_ammo_ids() if _ammo_control != null else []


func count_inventory_ammo(ammo_id: String) -> int:
	return _ammo_control.count_inventory_ammo(ammo_id) if _ammo_control != null else 0


func get_owned_compatible_ammo_ids() -> Array[String]:
	return _ammo_control.owned_compatible_ammo_ids() if _ammo_control != null else []


func change_ammo_type(ammo_id: String) -> bool:
	return _ammo_control.change_ammo_type(ammo_id) if _ammo_control != null else false


# ==================== 开火 ====================

# 当前武器允许的模式列表：默认模式排第一，方便切回来保持直觉
func get_available_fire_modes() -> Array[int]:
	return WeaponFireModeService.available_modes(_current_data)


func _ensure_fire_mode() -> void:
	WeaponFireModeService.ensure_mode(_current_data, _current_state)


func get_effective_fire_mode() -> int:
	return WeaponFireModeService.effective(_current_data, _current_state)


func get_fire_mode_display_name() -> String:
	return WeaponFireModeService.display_name(_current_data, _current_state)


# B 键：在允许的模式里循环；返回是否真的切换了
func toggle_fire_mode() -> bool:
	if not WeaponFireModeService.toggle(_current_data, _current_state):
		return false
	fire_mode_changed.emit(get_effective_fire_mode())
	return true


func _try_fire() -> void:
	if _fire_control != null:
		_fire_control.try_fire()


# 近战攻击：相机前方扇形，命中的敌人按近战技能等级加伤
func _melee_attack() -> void:
	if _fire_control != null:
		_fire_control.melee_attack()


# 黑肢/受伤惩罚：移动、散布、换弹、后坐
func _limb_penalties() -> Dictionary:
	return _context.limb_penalties() if _context != null else {
		"move_speed": 1.0, "jump": 1.0, "spread": 1.0, "reload": 1.0, "recoil": 1.0
	}


# 后坐力：相机（RecoilComponent）与 2D 武器视觉（WeaponView）分开处理
func _apply_recoil() -> void:
	if _fire_control != null:
		_fire_control.apply_recoil()






# 配件安装/卸载后由改装面板调用：刷新手感、美术覆盖层和 HUD 弹匣
func on_attachments_changed() -> void:
	if _attachment_view != null:
		_attachment_view.on_attachments_changed()


func _refresh_attachment_overlay() -> void:
	if _attachment_view != null:
		_attachment_view.refresh_overlay()


func _play_reload_sound() -> void:
	if _feedback != null:
		_feedback.play_reload_sound()


# 栓动武器：开火后短暂延迟再拉栓


func _spawn_projectile() -> void:
	if _fire_control != null:
		_fire_control.spawn_projectile()


# ==================== 换弹（转发 WeaponReloadCoordinator）====================
func _reload_anim_or_empty(anim: StringName) -> StringName:
	return _reload_coordinator.anim_or_empty(anim) if _reload_coordinator != null else &""


func _try_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.try_reload()


func _stage_one_time() -> float:
	return _reload_coordinator.stage_one_time() if _reload_coordinator != null else 0.05


func _stage_two_time() -> float:
	return _reload_coordinator.stage_two_time() if _reload_coordinator != null else 0.05


# ==================== 逐发装填 ====================
func _should_load_per_round(reload_amount: int) -> bool:
	return _reload_coordinator.should_load_per_round(reload_amount) if _reload_coordinator != null else false


func _per_round_step_time() -> float:
	return _reload_coordinator.per_round_step_time() if _reload_coordinator != null else 0.05


func _start_per_round_reload(ammo_id: String) -> void:
	if _per_round_control != null:
		_per_round_control.start(ammo_id)


func is_per_round_reloading() -> bool:
	return _per_round_control != null and _per_round_control.is_active()


func _cancel_per_round_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.cancel_per_round()


func _start_two_stage_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.start_two_stage()


func _start_reload_stage_two() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.start_stage_two()


func _resume_two_stage_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.resume_two_stage()


func _stash_reload_stage() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.stash_stage()


# ==================== 换弹进度（给 HUD 读条用）====================
func is_reloading() -> bool:
	return _reload_coordinator != null and _reload_coordinator.is_reloading()


func get_reload_progress() -> Dictionary:
	return _reload_coordinator.progress() if _reload_coordinator != null else {}


func _advance_reload(delta: float) -> void:
	if _reload_coordinator != null:
		_reload_coordinator.advance(delta)


func _apply_pending_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.apply_pending()


func _clear_pending_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.clear_pending()


func _finish_reload() -> void:
	if _reload_coordinator != null:
		_reload_coordinator.finish()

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
	if _context != null:
		_context.clear_weapon()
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
	return _loadout.target_slot_for(w_data, allow_replace) if _loadout != null else -1


# 外部（Player）尝试把捡到的武器塞给我们
func try_pickup_weapon(stack: ItemStack) -> bool:
	return _loadout.try_pickup_weapon(stack) if _loadout != null else false


# ==================== 装备与卸下 ====================

# 从背包中装备一把武器
func equip_from_backpack(stack: ItemStack) -> bool:
	return _loadout.equip_from_backpack(stack) if _loadout != null else false


# 把当前手里的武器卸下到背包
func unequip_current_to_backpack() -> bool:
	return unequip_slot_to_backpack(_current_index)


# 卸下指定槽位到背包（右键菜单/UI 用）
func unequip_slot_to_backpack(index: int) -> bool:
	return _loadout.unequip_slot_to_backpack(index) if _loadout != null else false


# 直接从槽位取走（丢弃/转移用，不经过背包）
func take_slot(index: int) -> ItemStack:
	if _loadout == null:
		return null
	var was_current := _current_index == index
	var stack := _loadout.take_slot(index)
	if stack == null:
		return null

	if was_current:
		_current_data = null
		_current_state = null
		if _context != null:
			_context.clear_weapon()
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
	return _context.encumbrance_spread_multiplier() if _context != null else 1.0
