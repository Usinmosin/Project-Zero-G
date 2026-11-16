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
var _interact_prompt: Label = null
var _interact_panel: PanelContainer = null
var _interact_list: VBoxContainer = null
var _health_parts_grid: GridContainer = null
var _health_part_labels: Array[Label] = []
var _status_box: VBoxContainer = null
var _status_controller: DamageController = null
var _status_timer: float = 0.0
var _ammo_switch_btn: Button = null
var _ammo_popup: PopupMenu = null
var _quick_bar: QuickUseBar = null
var _reload_box: HBoxContainer = null
var _reload_seg1: ProgressBar = null
var _reload_seg2: ProgressBar = null
var _reload_label: Label = null
var _reload_root: VBoxContainer = null
var _reload_rounds_box: HBoxContainer = null
var _reload_round_bars: Array[ProgressBar] = []


func _ready() -> void:
	add_to_group("hud")
	# 武器贴图是后添加的节点，给弹药/图标显式提高绘制层级
	_weapon_name_label.z_index = 20
	_weapon_icon.z_index = 20
	_reserve_ammo_label.z_index = 20
	_ammo_label.z_index = 20
	_build_interact_ui()
	_build_health_parts_ui()
	_build_status_ui()
	_build_ammo_switch_ui()
	_build_reload_ui()
	_quick_bar = QuickUseBar.new()
	add_child(_quick_bar)
	_quick_bar.z_index = 20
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
			_on_weapon_changed(weapon_controller.get_current_display_name())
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
		_status_controller = player.get_node_or_null("DamageController") as DamageController
		if _status_controller != null:
			if not _status_controller.effects_changed.is_connected(_update_status_ui):
				_status_controller.effects_changed.connect(_update_status_ui)
			_update_status_ui()

	# ---------- EventBus 命中/击杀订阅（只连一次）----------
	if not EventBus.enemy_hit.is_connected(_on_enemy_hit):
		EventBus.enemy_hit.connect(_on_enemy_hit)
	if not EventBus.enemy_killed.is_connected(_on_enemy_killed):
		EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_interact_ui() -> void:
	_interact_prompt = Label.new()
	_interact_prompt.name = "InteractPrompt"
	_interact_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_interact_prompt.offset_left = -240
	_interact_prompt.offset_top = 28
	_interact_prompt.offset_right = 240
	_interact_prompt.offset_bottom = 56
	_interact_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_prompt.add_theme_font_size_override("font_size", 16)
	_interact_prompt.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	_interact_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_interact_prompt.add_theme_constant_override("outline_size", 4)
	_interact_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_prompt.visible = false
	add_child(_interact_prompt)

	_interact_panel = PanelContainer.new()
	_interact_panel.name = "InteractMenu"
	_interact_panel.set_anchors_preset(Control.PRESET_CENTER)
	_interact_panel.offset_left = -190
	_interact_panel.offset_top = 64
	_interact_panel.offset_right = 190
	_interact_panel.offset_bottom = 64
	_interact_panel.grow_vertical = Control.GROW_DIRECTION_END
	_interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.07, 0.88)
	style.border_color = Color(0.3, 0.45, 0.6, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_interact_panel.add_theme_stylebox_override("panel", style)
	add_child(_interact_panel)

	_interact_list = VBoxContainer.new()
	_interact_list.add_theme_constant_override("separation", 3)
	_interact_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_panel.add_child(_interact_list)
	_interact_panel.visible = false


func show_interact(labels: Array, selected: int) -> void:
	if labels.is_empty():
		hide_interact()
		return
	_interact_prompt.visible = true
	if labels.size() == 1:
		_interact_prompt.text = "按 E 互动：%s" % str(labels[0])
		_interact_panel.visible = false
		return

	_interact_prompt.text = "滚轮选择 · 按 E 互动"
	_interact_panel.visible = true
	for child in _interact_list.get_children():
		_interact_list.remove_child(child)
		child.queue_free()
	for i in range(labels.size()):
		var label := Label.new()
		label.text = ("▶  " if i == selected else "    ") + str(labels[i])
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.86, 0.42) if i == selected else Color(0.82, 0.86, 0.9)
		)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_interact_list.add_child(label)
	_interact_panel.offset_bottom = _interact_panel.offset_top + 44 + labels.size() * 22


func hide_interact() -> void:
	if _interact_prompt != null:
		_interact_prompt.visible = false
	if _interact_panel != null:
		_interact_panel.visible = false


func _build_status_ui() -> void:
	_status_box = VBoxContainer.new()
	_status_box.name = "StatusEffects"
	_status_box.position = Vector2(20, 190)
	_status_box.custom_minimum_size = Vector2(300, 0)
	_status_box.add_theme_constant_override("separation", 2)
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_box)


func _update_status_ui() -> void:
	if _status_box == null:
		return
	for child in _status_box.get_children():
		child.queue_free()
	if _status_controller == null:
		return
	var names := {"bleed": "流血", "burn": "燃烧", "poison": "中毒", "emp": "EMP 干扰"}
	var colors := {
		"bleed": Color(1.0, 0.35, 0.35),
		"burn": Color(1.0, 0.65, 0.2),
		"poison": Color(0.55, 1.0, 0.4),
		"emp": Color(0.45, 0.8, 1.0),
	}
	for effect in _status_controller.get_effects_snapshot():
		var id := str(effect["id"])
		var label := Label.new()
		label.text = "%s %.1fs" % [names.get(id, id), float(effect["remaining"])]
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", colors.get(id, Color.WHITE))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_box.add_child(label)


# ==================== 换弹读条 ====================
func _build_reload_ui() -> void:
	_reload_root = VBoxContainer.new()
	_reload_root.name = "ReloadUI"
	_reload_root.anchor_left = 0.5
	_reload_root.anchor_right = 0.5
	_reload_root.anchor_top = 1.0
	_reload_root.anchor_bottom = 1.0
	_reload_root.offset_left = -150.0
	_reload_root.offset_right = 150.0
	_reload_root.offset_top = -112.0
	_reload_root.offset_bottom = -70.0
	_reload_root.add_theme_constant_override("separation", 3)
	_reload_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_root.z_index = 21
	_reload_root.visible = false
	add_child(_reload_root)

	_reload_box = HBoxContainer.new()
	_reload_box.name = "Segments"
	_reload_box.add_theme_constant_override("separation", 3)
	_reload_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_root.add_child(_reload_box)

	_reload_seg1 = _make_reload_segment(Color(1.0, 0.72, 0.3))
	_reload_seg2 = _make_reload_segment(Color(0.42, 0.85, 1.0))
	_reload_box.add_child(_reload_seg1)
	_reload_box.add_child(_reload_seg2)

	# 逐发装填：每发一根小读条
	_reload_rounds_box = HBoxContainer.new()
	_reload_rounds_box.name = "Rounds"
	_reload_rounds_box.add_theme_constant_override("separation", 3)
	_reload_rounds_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_rounds_box.visible = false
	_reload_root.add_child(_reload_rounds_box)

	_reload_label = Label.new()
	_reload_label.add_theme_font_size_override("font_size", 12)
	_reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reload_label.modulate = Color(0.9, 0.95, 1.0, 0.85)
	_reload_root.add_child(_reload_label)


func _make_reload_segment(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.08, 0.85)
	bg.border_color = Color(0.25, 0.3, 0.38, 0.9)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _ensure_round_bars(count: int) -> void:
	if _reload_rounds_box == null:
		return
	var want := clampi(count, 1, 12)
	while _reload_round_bars.size() < want:
		var bar := _make_reload_segment(Color(0.55, 0.9, 1.0))
		bar.custom_minimum_size = Vector2(18, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_stretch_ratio = 1.0
		_reload_rounds_box.add_child(bar)
		_reload_round_bars.append(bar)


func _update_reload_ui() -> void:
	if _reload_root == null or _weapon_controller == null:
		return
	var info: Dictionary = _weapon_controller.get_reload_progress()
	if not bool(info.get("active", false)):
		_reload_root.visible = false
		return
	_reload_root.visible = true
	var mode := str(info.get("mode", "single"))
	var stage := int(info.get("stage", 0))
	var stage_progress := float(info.get("stage_progress", 0.0))

	if mode == "per_round":
		_reload_box.visible = false
		_reload_rounds_box.visible = true
		var total_rounds := int(info.get("rounds_total", 1))
		var done := int(info.get("rounds_done", 0))
		_ensure_round_bars(total_rounds)
		for i in range(_reload_round_bars.size()):
			var bar := _reload_round_bars[i]
			bar.visible = i < total_rounds
			if i < done:
				bar.value = 1.0
				bar.modulate = Color(1, 1, 1, 0.75)
			elif i == done:
				bar.value = stage_progress
				bar.modulate = Color(1, 1, 1, 1)
			else:
				bar.value = 0.0
				bar.modulate = Color(1, 1, 1, 0.35)
		_reload_label.text = "装填 %d / %d" % [done, total_rounds]
		return

	_reload_box.visible = true
	_reload_rounds_box.visible = false
	if mode == "two_stage":
		var split := clampf(float(info.get("split", 0.5)), 0.05, 0.95)
		_reload_seg2.visible = true
		_reload_seg1.size_flags_stretch_ratio = split
		_reload_seg2.size_flags_stretch_ratio = 1.0 - split
		_reload_seg1.value = stage_progress if stage == 1 else 1.0
		_reload_seg2.value = stage_progress if stage == 2 else 0.0
		_reload_label.text = "退壳" if stage == 1 else "装填"
		_reload_seg1.modulate = Color(1, 1, 1, 1) if stage == 1 else Color(1, 1, 1, 0.55)
		_reload_seg2.modulate = Color(1, 1, 1, 1) if stage == 2 else Color(1, 1, 1, 0.35)
	else:
		_reload_seg2.visible = false
		_reload_seg1.size_flags_stretch_ratio = 1.0
		_reload_seg1.value = stage_progress
		_reload_seg1.modulate = Color(1, 1, 1, 1)
		_reload_label.text = "换弹"


func _build_ammo_switch_ui() -> void:
	_ammo_switch_btn = Button.new()
	_ammo_switch_btn.name = "AmmoSwitchButton"
	_ammo_switch_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_ammo_switch_btn.offset_left = -286.0
	_ammo_switch_btn.offset_top = 300.0
	_ammo_switch_btn.offset_right = -24.0
	_ammo_switch_btn.offset_bottom = 336.0
	_ammo_switch_btn.z_index = 20
	_ammo_switch_btn.custom_minimum_size = Vector2(250, 34)
	_ammo_switch_btn.add_theme_font_size_override("font_size", 12)
	_ammo_switch_btn.tooltip_text = "X：切换弹种"
	_ammo_switch_btn.pressed.connect(_open_ammo_selector)
	_ammo_switch_btn.visible = false
	add_child(_ammo_switch_btn)

	_ammo_popup = PopupMenu.new()
	_ammo_popup.name = "AmmoSwitchPopup"
	_ammo_popup.id_pressed.connect(_on_ammo_switch_selected)
	_ammo_popup.popup_hide.connect(_restore_mouse_after_ammo_ui)
	add_child(_ammo_popup)


func _refresh_ammo_switch_ui() -> void:
	if _ammo_switch_btn == null:
		return
	if _weapon_controller == null:
		_ammo_switch_btn.visible = false
		return
	var wd: WeaponData = _weapon_controller.get_current_weapon()
	if wd == null or wd.is_melee():
		_ammo_switch_btn.visible = false
		return
	var ids: Array[String] = _weapon_controller.get_owned_compatible_ammo_ids()
	_ammo_switch_btn.visible = ids.size() > 1
	if _ammo_switch_btn.visible:
		_ammo_switch_btn.text = "X  弹种：%s" % _weapon_controller.get_selected_ammo_name()


func _open_ammo_selector() -> void:
	if _weapon_controller == null or get_tree().paused:
		return
	var ids: Array[String] = _weapon_controller.get_owned_compatible_ammo_ids()
	if ids.size() <= 1:
		return
	_ammo_popup.clear()
	for id in ids:
		var ammo := ContentRegistry.get_item(id) as AmmoData
		var name := ammo.display_name if ammo != null else id
		_ammo_popup.add_item("%s  ×%d" % [name, _weapon_controller.count_inventory_ammo(id)])
		_ammo_popup.set_item_metadata(_ammo_popup.item_count - 1, id)
	_ammo_popup.popup_centered()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_ammo_switch_selected(id: int) -> void:
	var ammo_id := str(_ammo_popup.get_item_metadata(id))
	_ammo_popup.hide()
	if _weapon_controller != null:
		_weapon_controller.change_ammo_type(ammo_id)


func _restore_mouse_after_ammo_ui() -> void:
	if not get_tree().paused and UiState.is_raid():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ammo_switch") and not get_tree().paused:
		if _ammo_switch_btn != null and _ammo_switch_btn.visible:
			_open_ammo_selector()
			get_viewport().set_input_as_handled()


func _build_health_parts_ui() -> void:
	_health_parts_grid = GridContainer.new()
	_health_parts_grid.name = "HealthParts"
	_health_parts_grid.columns = 2
	_health_parts_grid.position = Vector2(20, 58)
	_health_parts_grid.add_theme_constant_override("h_separation", 10)
	_health_parts_grid.add_theme_constant_override("v_separation", 1)
	_health_parts_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_health_parts_grid)
	for i in range(7):
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 12)
		label.custom_minimum_size = Vector2(145, 0)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_health_parts_grid.add_child(label)
		_health_part_labels.append(label)


func _update_health_parts() -> void:
	if _health_part_labels.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player")
	var health: HealthComponent = null
	if player != null:
		health = player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return
	var snapshot := health.get_parts_snapshot()
	for i in range(mini(snapshot.size(), _health_part_labels.size())):
		var p: Dictionary = snapshot[i]
		var label := _health_part_labels[i]
		if bool(p["blacked"]):
			label.text = "%s  黑肢" % String(p["name"])
			label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
		else:
			label.text = "%s  %d/%d" % [String(p["name"]), int(ceil(float(p["current"]))), int(ceil(float(p["max"])))]
			label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.92))


# ==================== 每帧：Raid 倒计时 / 撤离进度 ====================
func _process(_delta: float) -> void:
	_status_timer += _delta
	if _status_timer >= 0.2:
		_status_timer = 0.0
		_update_status_ui()
		_refresh_ammo_switch_ui()
		if _quick_bar != null:
			_quick_bar.refresh()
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

	_update_reload_ui()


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
		var ammo_name: String = _weapon_controller.get_selected_ammo_name()
		_reserve_ammo_label.text = "备弹 %d" % _weapon_controller.get_current_reserve_ammo()
		if ammo_name != "":
			_reserve_ammo_label.text += " · " + ammo_name
	_refresh_ammo_switch_ui()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "%d / %d" % [int(current), int(maximum)]
	_update_health_parts()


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
