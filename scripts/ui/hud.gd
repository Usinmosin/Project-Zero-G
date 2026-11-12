extends CanvasLayer

# 局内 HUD：武器/弹药、血量、背包容量、Raid 倒计时与撤离进度。
# 只负责显示，不参与任何玩法逻辑。

@onready var _crosshair: Control = $Crosshair

# 声音
@onready var _hit_sound: AudioStreamPlayer = $HitSound
@onready var _kill_sound: AudioStreamPlayer = $KillSound
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound

# UI
@onready var _ammo_label: Label = $AmmoLabel
@onready var _weapon_name_label: Label = $WeaponNameLabel # 武器名字显示
@onready var _weapon_icon: TextureRect = $WeaponIcon
@onready var _reserve_ammo_label: Label = $ReserveAmmoLabel
@onready var _health_bar: ProgressBar = $HealthBar
@onready var _health_label: Label = $HealthBar/HealthLabel
@onready var _timer_label: Label = $RaidTimerLabel
@onready var _raid_status_label: Label = $RaidStatusLabel

# 背包 UI
@onready var _volume_bar: ProgressBar = $InventoryUI/VolumeBar
@onready var _volume_label: Label = $InventoryUI/VolumeLabel
@onready var _weight_bar: ProgressBar = $InventoryUI/WeightBar
@onready var _weight_label: Label = $InventoryUI/WeightLabel

var _crosshair_tween: Tween
var _last_health: float = 0.0
var _weapon_controller: Node = null


func _ready() -> void:
	# 等一帧，确保场景里所有节点都已经 ready
	await get_tree().process_frame

	# ---------- 武器订阅 ----------
	var weapon_controller := get_tree().get_first_node_in_group("weapon_controller")
	_weapon_controller = weapon_controller
	if weapon_controller == null:
		push_warning("HUD 没有找到 weapon_controller 组的节点")
	else:
		if not weapon_controller.ammo_changed.is_connected(_on_ammo_changed):
			weapon_controller.ammo_changed.connect(_on_ammo_changed)
		if not weapon_controller.weapon_changed.is_connected(_on_weapon_changed):
			weapon_controller.weapon_changed.connect(_on_weapon_changed)
		_on_ammo_changed(weapon_controller.get_current_ammo(), weapon_controller.get_current_max_ammo())
		if weapon_controller._current_data != null:
			_on_weapon_changed(weapon_controller._current_data.display_name)
		_update_weapon_visual()

	# ---------- 玩家订阅（血量 UI + 受伤音效）----------
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_warning("HUD 没有找到 player 组的节点")
	else:
		if not player.health_changed.is_connected(_on_health_changed):
			player.health_changed.connect(_on_health_changed)
		if not player.health_changed.is_connected(_on_health_changed_sound):
			player.health_changed.connect(_on_health_changed_sound)
		# 主动拉一次初始血量，同时初始化 _last_health
		_last_health = player._health
		_on_health_changed(player._health, player.max_health)
		if player.inventory:
			if not player.inventory.inventory_changed.is_connected(_on_inventory_changed):
				player.inventory.inventory_changed.connect(_on_inventory_changed)
			_on_inventory_changed()
		else:
			push_warning("HUD: 玩家身上没找到 inventory")

	# ---------- EventBus 命中/击杀订阅（只连一次）----------
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)


# ==================== 每帧：Raid 倒计时 / 撤离进度 ====================
func _process(_delta: float) -> void:
	var session = get_tree().get_first_node_in_group("raid_session")
	if session != null and session.has_method("get_time_left"):
		var left: float = session.get_time_left()
		var total := int(ceil(left))
		_timer_label.text = "剩余 %02d:%02d" % [int(total / 60.0), total % 60]
		if left <= 60.0:
			_timer_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
		else:
			_timer_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))

	var zone = get_tree().get_first_node_in_group("extraction_zone")
	if zone != null and zone.has_method("is_player_inside") and zone.is_player_inside():
		_raid_status_label.text = "撤离中… %.1f / %.0f 秒" % [zone.get_hold_elapsed(), zone.get_hold_time()]
	elif _raid_status_label.text != "":
		_raid_status_label.text = ""


# ==================== 武器 / 血量 ====================
func _on_ammo_changed(current: int, maximum: int) -> void:
	if _weapon_controller != null:
		var weapon: WeaponData = _weapon_controller.get_current_weapon()
		if weapon != null and weapon.is_melee():
			_ammo_label.text = "近战"
			_update_weapon_visual()
			return
	_ammo_label.text = "%d / %d" % [current, maximum]
	_update_weapon_visual()


func _on_weapon_changed(weapon_name: String) -> void:
	_weapon_name_label.text = weapon_name
	_update_weapon_visual()


# 当前武器 2D 贴图 + 备弹；没有贴图时保持空图标
func _update_weapon_visual() -> void:
	if _weapon_controller == null:
		_weapon_icon.texture = null
		_reserve_ammo_label.text = "备弹 0"
		return
	var weapon: WeaponData = _weapon_controller.get_current_weapon()
	_weapon_icon.texture = weapon.icon if weapon != null else null
	if weapon != null and weapon.is_melee():
		_reserve_ammo_label.text = "近战武器"
	else:
		_reserve_ammo_label.text = "备弹 %d" % _weapon_controller.get_current_reserve_ammo()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "%d / %d" % [int(current), int(maximum)]


func _on_health_changed_sound(current: float, _maximum: float) -> void:
	# 只在血量减少时播放受伤音效
	if current < _last_health and _hurt_sound.stream != null:
		_hurt_sound.pitch_scale = randf_range(0.9, 1.0)
		_hurt_sound.play()
	# 无论是否播放，都要更新上一帧血量
	_last_health = current


func _on_enemy_hit() -> void:
	# 准星反馈
	_flash_crosshair(Color(1, 1, 1, 0.6), 1.15)
	# 命中音效，轻微随机音高
	if _hit_sound.stream != null:
		_hit_sound.pitch_scale = randf_range(0.92, 1.08)
		_hit_sound.play()


func _on_enemy_killed() -> void:
	# 准星反馈
	_flash_crosshair(Color(1, 0.3, 0.3, 1.0), 1.4)
	# 击杀音效
	if _kill_sound.stream != null:
		_kill_sound.play()


func _flash_crosshair(flash_color: Color, flash_scale: float) -> void:
	if _crosshair_tween and _crosshair_tween.is_running():
		_crosshair_tween.kill()

	_crosshair.modulate = flash_color
	_crosshair.scale = Vector2(flash_scale, flash_scale)

	_crosshair_tween = create_tween()
	_crosshair_tween.set_parallel(true)
	_crosshair_tween.tween_property(_crosshair, "modulate", Color.WHITE, 0.15)
	_crosshair_tween.tween_property(_crosshair, "scale", Vector2.ONE, 0.15)


# ==================== 背包 UI 更新 ====================
func _on_inventory_changed() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.inventory == null:
		return

	var inv: Inventory = player.inventory
	# 更新容积
	_volume_bar.max_value = inv.max_volume
	_volume_bar.value = inv.get_total_volume()
	_volume_label.text = "容积: %.1f / %.1f" % [inv.get_total_volume(), inv.max_volume]

	# 更新负重
	_weight_bar.max_value = inv.max_weight
	_weight_bar.value = inv.get_total_weight()
	_weight_label.text = "负重: %.1f / %.1f" % [inv.get_total_weight(), inv.max_weight]

	# 超重时变红
	if inv.is_overweight():
		_weight_bar.modulate = Color(1.0, 0.2, 0.2)
	else:
		_weight_bar.modulate = Color.WHITE

	# 备弹会随拾取/装填/退出弹匣变化
	_update_weapon_visual()
