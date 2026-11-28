extends Control

# ============================================================================
# 武器贴图对齐工具（开发用，不参与正式游戏流程）
#
# 解决的问题：以前导入新武器贴图后，只能靠公式 / 反复进游戏猜
#   screen_offset / screen_scale / sprite_offset，透明边距一大就永远对不上。
# 现在：在真实 HUD 布局下实时预览，鼠标拖动 / 滚轮缩放，满意后写回武器 .tres。
#
# 启动方式（二选一）：
#   1) 编辑器里打开本场景，按 F6 运行
#   2) 命令行：godot --path . res://tools/weapon_aligner.tscn
# 体检模式（不开窗口，列出全部武器贴图的尺寸 / 内容框 / 建议缩放）：
#   godot --headless --path . res://tools/weapon_aligner.tscn -- --audit
# 其它开发自检参数：--snapshot=<png> / --fit / --weapon=<id> / --save-test=<临时 .tres>
#
# 注意：保存写的是 .tres，只在“编辑器里运行”或“可写 res://”时有效；
#       正式导出包（pck 只读）里保存会失败。
#
# 与 HUD 的对应（改 scenes/ui/hud.tscn 的 WeaponView / WeaponSprite 时同步下面常量）：
#   WeaponView 锚点 = (视口宽 / 2 + 175, 视口高 - 224)；WeaponSprite.scale = 2.475
# ============================================================================

const BASE_SCALE := 2.475          # 与 scenes/ui/hud.tscn 的 WeaponSprite.scale 保持一致
const ANCHOR_X := 175.0            # WeaponView 锚点相对屏幕中心的 x 偏移
const ANCHOR_Y := 224.0            # WeaponView 锚点相对屏幕底部的 y 偏移
const DEFAULT_TARGET_WIDTH := 30.0 # 自动贴合默认目标：内容宽度占屏幕宽度的百分比
const BACKUP_DIR := "user://weapon_aligner_backup"

var _stage: Control = null
var _sprite: AnimatedSprite2D = null
var _panel: PanelContainer = null
var _weapon_option: OptionButton = null
var _path_label: Label = null
var _anim_row: HBoxContainer = null
var _readout: Label = null
var _offset_x: SpinBox = null
var _offset_y: SpinBox = null
var _scale_box: SpinBox = null
var _tex_x: SpinBox = null
var _tex_y: SpinBox = null
var _target_width: SpinBox = null
var _status: Label = null
var _viewport_info: Label = null

var _weapons: Array[WeaponData] = []
var _weapon: WeaponData = null
var _anim_buttons: Dictionary = {}

var _screen_offset := Vector2.ZERO
var _screen_scale := 0.0          # 0 = 用 HUD 默认倍率（与 WeaponData 的语义一致）
var _sprite_offset := Vector2.ZERO

var _dragging := false
var _drag_sprite_offset := false
var _syncing := false
var _audit_mode := false
var _snapshot_path := ""
var _save_test_path := ""
var _weapon_arg := ""
var _fit_on_start := false
var _bbox_cache: Dictionary = {}


func _ready() -> void:
	_weapons = _collect_weapons()

	var user_args := OS.get_cmdline_user_args()
	if user_args.has("--audit"):
		_audit_mode = true
		_run_audit()
		get_tree().quit()
		return
	for arg in user_args:
		if arg.begins_with("--snapshot="):
			_snapshot_path = arg.trim_prefix("--snapshot=")
		elif arg == "--snapshot":
			_snapshot_path = "user://weapon_aligner_snapshot.png"
		elif arg.begins_with("--save-test="):
			_save_test_path = arg.trim_prefix("--save-test=")
		elif arg.begins_with("--weapon="):
			_weapon_arg = arg.trim_prefix("--weapon=")
		elif arg == "--fit":
			_fit_on_start = true
	if _save_test_path != "":
		_run_save_test()
		get_tree().quit()
		return

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

	# 编辑器里打开场景时显示的占位提示
	var editor_hint := get_node_or_null("EditorHint") as Label
	if editor_hint != null:
		editor_hint.hide()
		editor_hint.queue_free()

	_build_stage()
	_build_panel()
	_build_viewport_info()

	if _weapons.is_empty():
		_set_status("ContentRegistry 里没有武器，先检查 data/weapons/。")
		return

	var initial_index := 0
	if _weapon_arg != "":
		for index in _weapons.size():
			if _weapons[index].id == _weapon_arg:
				initial_index = index
				break
	_load_weapon(initial_index)
	get_viewport().size_changed.connect(_apply)
	_set_status("选武器 → 调整 → 保存到 .tres。")
	if _fit_on_start:
		_auto_fit()
	if _snapshot_path != "":
		_take_snapshot()


# ==================== 构建界面 ====================
func _build_stage() -> void:
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = Vector2(40.0, 40.0)
	add_child(_stage)

	_sprite = AnimatedSprite2D.new()
	_sprite.name = "WeaponSprite"
	_sprite.centered = true
	_sprite.scale = Vector2.ONE * BASE_SCALE
	_stage.add_child(_sprite)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 16.0
	_panel.offset_top = 16.0
	_panel.offset_right = 376.0
	_panel.offset_bottom = -16.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.078, 0.092, 0.94)
	style.border_color = Color(0.32, 0.42, 0.52, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_panel.add_child(outer)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	box.add_child(_label("武器贴图对齐", 22, Color(0.95, 0.9, 0.7)))
	var subtitle := _label("直接改武器 .tres 的屏幕位置 / 缩放 / 贴图偏移", 11, Color(1, 1, 1, 0.42))
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(subtitle)
	box.add_child(HSeparator.new())

	_syncing = true

	_weapon_option = OptionButton.new()
	_weapon_option.custom_minimum_size = Vector2(0, 30)
	_weapon_option.item_selected.connect(_on_weapon_selected)
	box.add_child(_weapon_option)
	for weapon in _weapons:
		_weapon_option.add_item("%s  (%s)" % [weapon.display_name, weapon.id])

	_path_label = _label("", 11, Color(1, 1, 1, 0.45))
	_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_path_label)

	box.add_child(_section("预览动画"))
	_anim_row = HBoxContainer.new()
	_anim_row.add_theme_constant_override("separation", 4)
	box.add_child(_anim_row)

	box.add_child(_section("读数"))
	_readout = _label("", 12, Color(0.72, 0.86, 1.0))
	box.add_child(_readout)

	box.add_child(_section("参数"))
	var offset_row := _vector_row(box, "屏幕偏移", -4000.0, 4000.0)
	_offset_x = offset_row[0]
	_offset_y = offset_row[1]

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 6)
	var scale_label := _label("缩放倍数", 12, Color(0.72, 0.74, 0.78))
	scale_label.custom_minimum_size = Vector2(70.0, 0.0)
	scale_row.add_child(scale_label)
	_scale_box = _spin(0.0, 4.0)
	_scale_box.step = 0.01
	_scale_box.tooltip_text = "0 = 使用 HUD 默认 2.475；实际缩放 = 2.475 × 本值"
	scale_row.add_child(_scale_box)
	box.add_child(scale_row)
	box.add_child(_label("0 = 使用 HUD 默认 2.475；数值越大枪越大", 10, Color(1, 1, 1, 0.35)))

	var tex_row := _vector_row(box, "贴图偏移", -4096.0, 4096.0)
	_tex_x = tex_row[0]
	_tex_y = tex_row[1]

	var fit_row := HBoxContainer.new()
	fit_row.add_theme_constant_override("separation", 6)
	var fit_label := _label("目标占屏宽", 12, Color(0.72, 0.74, 0.78))
	fit_label.custom_minimum_size = Vector2(70.0, 0.0)
	fit_row.add_child(fit_label)
	_target_width = _spin(5.0, 100.0)
	_target_width.step = 1.0
	_target_width.value = DEFAULT_TARGET_WIDTH
	_target_width.suffix = "%"
	fit_row.add_child(_target_width)
	var fit_button := _button("自动贴合")
	fit_button.tooltip_text = "按内容框（去掉透明边距）自动算缩放，并把枪摆到屏幕下方"
	fit_button.pressed.connect(_auto_fit)
	fit_row.add_child(fit_button)
	box.add_child(fit_row)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	var reset_button := _button("重置")
	reset_button.tooltip_text = "恢复成 .tres 里当前保存的值"
	reset_button.pressed.connect(_reset_values)
	actions.add_child(reset_button)
	var copy_button := _button("复制参数")
	copy_button.tooltip_text = "复制成 GDScript 片段，方便手写或贴到别处"
	copy_button.pressed.connect(_copy_values)
	actions.add_child(copy_button)
	box.add_child(actions)

	var save_button := _button("保存到 .tres", 40)
	save_button.add_theme_color_override("font_color", Color(0.78, 1.0, 0.78))
	save_button.pressed.connect(_save)
	box.add_child(save_button)

	var hint := _label(
		"拖拽 = 屏幕偏移　Shift+拖拽 = 贴图偏移\n滚轮 = 缩放　方向键 = ±1px（Shift = ±10px）\nAlt+方向键 = 贴图偏移　H = 隐藏面板　Esc = 退出",
		10, Color(1, 1, 1, 0.48))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)

	# 状态固定在面板底部，不跟内容一起滚走
	_status = _label("", 11, Color(1, 1, 1, 0.72))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0.0, 34.0)
	outer.add_child(_status)

	_syncing = false


func _build_viewport_info() -> void:
	_viewport_info = Label.new()
	_viewport_info.name = "ViewportInfo"
	_viewport_info.anchor_left = 1.0
	_viewport_info.anchor_top = 0.0
	_viewport_info.anchor_right = 1.0
	_viewport_info.anchor_bottom = 0.0
	_viewport_info.offset_left = -560.0
	_viewport_info.offset_top = 12.0
	_viewport_info.offset_right = -16.0
	_viewport_info.offset_bottom = 36.0
	_viewport_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_viewport_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_info.add_theme_font_size_override("font_size", 12)
	_viewport_info.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	add_child(_viewport_info)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _section(text: String) -> Label:
	var label := _label("—— %s ——" % text, 12, Color(0.62, 0.78, 0.95, 0.85))
	return label


func _spin(min_value: float, max_value: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 0.1
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.custom_minimum_size = Vector2(96.0, 28.0)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value_changed.connect(_on_fields_changed)
	return spin


func _vector_row(parent: VBoxContainer, text: String, min_value: float, max_value: float) -> Array[SpinBox]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := _label(text, 12, Color(0.72, 0.74, 0.78))
	label.custom_minimum_size = Vector2(70.0, 0.0)
	row.add_child(label)
	var spin_x := _spin(min_value, max_value)
	spin_x.prefix = "X "
	var spin_y := _spin(min_value, max_value)
	spin_y.prefix = "Y "
	row.add_child(spin_x)
	row.add_child(spin_y)
	parent.add_child(row)
	var out: Array[SpinBox] = [spin_x, spin_y]
	return out


func _button(text: String, min_height: float = 30.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, min_height)
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


# ==================== 数据 ====================
func _collect_weapons() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for item in ContentRegistry.get_all_items():
		if item is WeaponData:
			out.append(item as WeaponData)
	out.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return a.id < b.id)
	return out


func _on_weapon_selected(index: int) -> void:
	_load_weapon(index)


func _load_weapon(index: int) -> void:
	if index < 0 or index >= _weapons.size():
		return
	var dropped_unsaved := false
	if _weapon != null and _weapon != _weapons[index]:
		dropped_unsaved = not (_weapon.screen_offset.is_equal_approx(_screen_offset) \
			and is_equal_approx(_weapon.screen_scale, _screen_scale) \
			and _weapon.sprite_offset.is_equal_approx(_sprite_offset))
	_syncing = true
	_weapon = _weapons[index]
	if _weapon_option != null:
		_weapon_option.select(index)
	_screen_offset = _weapon.screen_offset
	_screen_scale = _weapon.screen_scale
	_sprite_offset = _weapon.sprite_offset
	if _sprite != null:
		_sprite.sprite_frames = _weapon.sprite_frames
		_sprite.visible = _weapon.sprite_frames != null
	if _path_label != null:
		_path_label.text = _weapon.resource_path if _weapon.resource_path != "" else "（没有 .tres 路径，不能写回）"
	_rebuild_anim_buttons()
	_syncing = false
	_play_first()
	_apply()
	if dropped_unsaved:
		_set_status("注意：上一把武器没保存的调整已丢弃。")


func _rebuild_anim_buttons() -> void:
	_anim_buttons.clear()
	for child in _anim_row.get_children():
		_anim_row.remove_child(child)
		child.queue_free()

	var frames := _weapon.sprite_frames if _weapon != null else null
	if frames == null:
		_anim_row.add_child(_label("无 SpriteFrames", 12, Color(1, 0.6, 0.5)))
		return

	var names := frames.get_animation_names()
	if names.is_empty():
		_anim_row.add_child(_label("无动画", 12, Color(1, 0.6, 0.5)))
		return

	var group := ButtonGroup.new()
	for raw_name in names:
		var anim := StringName(raw_name)
		var button := Button.new()
		button.text = String(anim)
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0.0, 28.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 11)
		button.pressed.connect(_play.bind(anim))
		_anim_row.add_child(button)
		_anim_buttons[String(anim)] = button


func _play_first() -> void:
	var frames := _weapon.sprite_frames if _weapon != null else null
	if frames == null:
		return
	var names := frames.get_animation_names()
	if names.is_empty():
		return
	var anim := &"idle" if frames.has_animation(&"idle") else StringName(names[0])
	_play(anim)


func _play(anim: StringName) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim):
		return
	_sprite.stop()
	_sprite.animation = anim
	_sprite.frame = 0
	_sprite.speed_scale = 1.0
	_sprite.play(anim)
	if _anim_buttons.has(String(anim)):
		(_anim_buttons[String(anim)] as Button).set_pressed_no_signal(true)
	queue_redraw()


# ==================== 坐标 / 缩放 ====================
func _effective_scale() -> float:
	return BASE_SCALE * (_screen_scale if _screen_scale > 0.0 else 1.0)


func _base_stage_pos() -> Vector2:
	var viewport_size := get_viewport_rect().size
	return Vector2(viewport_size.x * 0.5 + ANCHOR_X, viewport_size.y - ANCHOR_Y)


func _apply() -> void:
	if _sprite == null or _stage == null:
		return
	_stage.position = _base_stage_pos() + _screen_offset
	_sprite.scale = Vector2.ONE * _effective_scale()
	_sprite.offset = _sprite_offset
	_push_ui()
	queue_redraw()


func _push_ui() -> void:
	if _offset_x == null or _scale_box == null:
		return
	_offset_x.set_value_no_signal(_screen_offset.x)
	_offset_y.set_value_no_signal(_screen_offset.y)
	_scale_box.set_value_no_signal(_screen_scale)
	_tex_x.set_value_no_signal(_sprite_offset.x)
	_tex_y.set_value_no_signal(_sprite_offset.y)
	_update_readout()
	if _viewport_info != null:
		var viewport_size := get_viewport_rect().size
		var base := _base_stage_pos()
		_viewport_info.text = "视口 %d × %d　·　HUD 锚点 (%d, %d)" % [
			int(viewport_size.x), int(viewport_size.y), int(base.x), int(base.y)
		]


func _update_readout() -> void:
	if _readout == null:
		return
	if _weapon == null or _weapon.sprite_frames == null:
		_readout.text = "该武器没有 SpriteFrames。"
		return
	var texture := _current_texture()
	if texture == null:
		_readout.text = "SpriteFrames 里没有可用帧。"
		return
	var bbox := _bbox_of(texture)
	var texture_size := texture.get_size()
	var effective := _effective_scale()
	var screen_size := Vector2(bbox.size) * effective
	var viewport_width := maxf(get_viewport_rect().size.x, 1.0)
	_readout.text = "贴图  %d × %d\n内容框  %d × %d @ (%d, %d)\n有效缩放  %.3f（2.475 × %.3f）\n屏幕尺寸  %.0f × %.0f px（占屏宽 %.1f%%）" % [
		int(texture_size.x), int(texture_size.y),
		bbox.size.x, bbox.size.y, bbox.position.x, bbox.position.y,
		effective, _screen_scale if _screen_scale > 0.0 else 1.0,
		screen_size.x, screen_size.y, screen_size.x / viewport_width * 100.0,
	]


func _current_texture() -> Texture2D:
	if _weapon == null:
		return null
	return _first_frame_texture(_weapon.sprite_frames)


func _first_frame_texture(frames: SpriteFrames) -> Texture2D:
	if frames == null:
		return null
	var anim := &"idle" if frames.has_animation(&"idle") else &""
	if anim == &"":
		var names := frames.get_animation_names()
		if names.is_empty():
			return null
		anim = StringName(names[0])
	if frames.get_frame_count(anim) <= 0:
		return null
	return frames.get_frame_texture(anim, 0)


# 贴图内容框（去掉全透明边距）。结果按 Texture2D 缓存，拖动时不用反复读像素。
func _bbox_of(texture: Texture2D) -> Rect2i:
	var key := texture.get_instance_id()
	if _bbox_cache.has(key):
		return _bbox_cache[key]

	var result := Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
	var image := texture.get_image()
	if image != null:
		var used := image.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			result = used
	_bbox_cache[key] = result
	return result


# 内容框在屏幕上的矩形（青色框）
func _content_screen_rect() -> Rect2:
	if _weapon == null or _sprite == null or _sprite.sprite_frames == null:
		return Rect2()
	var texture := _current_texture()
	if texture == null:
		return Rect2()
	var bbox := _bbox_of(texture)
	var texture_size := texture.get_size()
	var local := _sprite_offset + Vector2(bbox.position) - texture_size * 0.5
	var effective := _effective_scale()
	return Rect2(_stage.position + local * effective, Vector2(bbox.size) * effective)


# ==================== 交互 ====================
func _on_fields_changed(_value: float) -> void:
	if _syncing or _offset_x == null or _scale_box == null:
		return
	_screen_offset = Vector2(_offset_x.value, _offset_y.value)
	_screen_scale = _scale_box.value
	_sprite_offset = Vector2(_tex_x.value, _tex_y.value)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if _audit_mode:
		return

	if event is InputEventKey and event.pressed:
		_handle_key(event)
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				get_viewport().gui_release_focus()
				_dragging = true
				_drag_sprite_offset = event.shift_pressed
			else:
				_dragging = false
			get_viewport().set_input_as_handled()
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var factor := 1.02 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.02
			_screen_scale = clampf((_screen_scale if _screen_scale > 0.0 else 1.0) * factor, 0.02, 4.0)
			_apply()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and _dragging:
		if _drag_sprite_offset:
			_sprite_offset += event.relative / maxf(_effective_scale(), 0.001)
		else:
			_screen_offset += event.relative
		_apply()
		get_viewport().set_input_as_handled()


func _handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_H:
			if _panel != null:
				_panel.visible = not _panel.visible
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			var step := 10.0 if event.shift_pressed else 1.0
			var direction := Vector2.ZERO
			if event.keycode == KEY_LEFT:
				direction.x = -1.0
			elif event.keycode == KEY_RIGHT:
				direction.x = 1.0
			elif event.keycode == KEY_UP:
				direction.y = -1.0
			else:
				direction.y = 1.0
			if event.alt_pressed:
				_sprite_offset += direction * step
			else:
				_screen_offset += direction * step
			_apply()
		_:
			return
	get_viewport().set_input_as_handled()


# ==================== 自动贴合 / 重置 / 复制 / 保存 ====================
# 按“内容框宽度 = 目标占屏宽”反推缩放，再把内容框底边中点摆到屏幕下方。
func _auto_fit() -> void:
	var texture := _current_texture()
	if texture == null:
		_set_status("没有贴图，无法自动贴合。")
		return
	var bbox := _bbox_of(texture)
	if bbox.size.x <= 0 or bbox.size.y <= 0:
		_set_status("内容框为空（整张图透明？）。")
		return

	var texture_size := texture.get_size()
	var viewport_size := get_viewport_rect().size
	var target_px := viewport_size.x * clampf(_target_width.value, 1.0, 100.0) * 0.01
	_screen_scale = clampf(target_px / (float(bbox.size.x) * BASE_SCALE), 0.02, 4.0)

	var effective := _effective_scale()
	var content_center_local := _sprite_offset + Vector2(bbox.position) + Vector2(bbox.size) * 0.5 - texture_size * 0.5
	var target_center := Vector2(
		viewport_size.x * 0.5 + ANCHOR_X,
		viewport_size.y - 12.0 - float(bbox.size.y) * effective * 0.5
	)
	_screen_offset = target_center - _base_stage_pos() - content_center_local * effective
	_apply()
	_set_status("已自动贴合：缩放 ×%.3f，内容宽约占屏 %.1f%%。再微调位置后保存。" % [
		_screen_scale, float(bbox.size.x) * effective / maxf(viewport_size.x, 1.0) * 100.0
	])


func _reset_values() -> void:
	if _weapon == null:
		return
	_screen_offset = _weapon.screen_offset
	_screen_scale = _weapon.screen_scale
	_sprite_offset = _weapon.sprite_offset
	_apply()
	_set_status("已恢复为 .tres 里当前的值。")


func _copy_values() -> void:
	var text := "screen_offset = Vector2(%s, %s)\nscreen_scale = %s\nsprite_offset = Vector2(%s, %s)" % [
		_num(_screen_offset.x), _num(_screen_offset.y),
		_num(_screen_scale),
		_num(_sprite_offset.x), _num(_sprite_offset.y),
	]
	DisplayServer.clipboard_set(text)
	_set_status("参数已复制到剪贴板：\n" + text)


func _save() -> void:
	if _weapon == null:
		return
	var path := _weapon.resource_path
	if path == "":
		_set_status("这个武器不是从 .tres 加载的，无法写回。")
		return

	var original := FileAccess.get_file_as_string(path)
	if original == "":
		_set_status("读不到 %s，无法保存。" % path)
		return
	var patched := _patch_weapon_text(original, _screen_offset, _screen_scale, _sprite_offset)
	if patched == "":
		_set_status("%s 不是标准 .tres 文本，无法安全改写。" % path)
		return
	if patched == original:
		_set_status("参数没有变化，不需要保存。")
		return

	# 先备份原文；写坏 / 回读不一致时用原文件还原
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var backup_path := BACKUP_DIR.path_join(path.get_file())
	var backup_file := FileAccess.open(backup_path, FileAccess.WRITE)
	if backup_file != null:
		backup_file.store_string(original)
		backup_file.close()
	else:
		backup_path = ""

	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_set_status("写入失败（res:// 只读？）：%s" % path)
		return
	file.store_string(patched)
	file.close()

	# 回读校验；不一致就把原文写回去
	var reloaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as WeaponData
	var ok := reloaded != null \
		and reloaded.screen_offset.is_equal_approx(_screen_offset) \
		and is_equal_approx(reloaded.screen_scale, _screen_scale) \
		and reloaded.sprite_offset.is_equal_approx(_sprite_offset)
	if not ok:
		var restore_file := FileAccess.open(path, FileAccess.WRITE)
		if restore_file != null:
			restore_file.store_string(original)
			restore_file.close()
		_set_status("回读值不一致，已还原原文件。请检查 %s。" % path)
		return

	# 同步内存里的资源，免得切回这把枪又读回旧值
	_weapon.screen_offset = _screen_offset
	_weapon.screen_scale = _screen_scale
	_weapon.sprite_offset = _sprite_offset

	var backup_hint := ""
	if backup_path != "":
		backup_hint = "\n备份：%s" % ProjectSettings.globalize_path(backup_path)
	_set_status("已保存 %s%s" % [path, backup_hint])
	print("[WeaponAligner] 保存 %s：screen_offset=%s screen_scale=%s sprite_offset=%s" % [
		path, _screen_offset, _screen_scale, _sprite_offset
	])


# 只替换 .tres 里的三行，不重写整个文件：uid、属性顺序、其余内容都保持原样，
# git diff 只有三行改动。字段缺失时插到 [resource] 的 script 行后面。
func _patch_weapon_text(text: String, offset: Vector2, scale: float, sprite_offset: Vector2) -> String:
	var values := {
		"screen_offset": "Vector2(%s, %s)" % [_num(offset.x), _num(offset.y)],
		"screen_scale": _num(scale),
		"sprite_offset": "Vector2(%s, %s)" % [_num(sprite_offset.x), _num(sprite_offset.y)],
	}
	var lines := text.split("\n")
	var out: Array[String] = []
	var seen: Dictionary = {}
	var resource_line := -1

	for line in lines:
		var stripped := line.strip_edges()
		if stripped == "[resource]":
			resource_line = out.size()
		var handled := false
		for key in values:
			if stripped.begins_with(key + " ="):
				out.append("%s = %s" % [key, values[key]])
				seen[key] = true
				handled = true
				break
		if not handled:
			out.append(line)

	if seen.size() >= values.size():
		return "\n".join(out)
	if resource_line < 0:
		return ""

	# 缺字段时只补“非默认值”，避免点一下保存就给默认值平白加两行 diff
	var missing: Array[String] = []
	if not seen.has("screen_offset") and not offset.is_zero_approx():
		missing.append("screen_offset = %s" % values["screen_offset"])
	if not seen.has("screen_scale") and not is_zero_approx(scale):
		missing.append("screen_scale = %s" % values["screen_scale"])
	if not seen.has("sprite_offset") and not sprite_offset.is_zero_approx():
		missing.append("sprite_offset = %s" % values["sprite_offset"])
	if missing.is_empty():
		return "\n".join(out)

	var insert_at := resource_line + 1
	if insert_at < out.size() and out[insert_at].strip_edges().begins_with("script ="):
		insert_at += 1
	for index in range(missing.size() - 1, -1, -1):
		out.insert(insert_at, missing[index])
	return "\n".join(out)


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text


# 开发自检用：渲染一帧存成 PNG，用来肉眼检查布局 / 预览是否正常
func _take_snapshot() -> void:
	for index in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(_snapshot_path)
	print("[WeaponAligner] 截图 %s：%s" % [ProjectSettings.globalize_path(_snapshot_path), error_string(error)])
	get_tree().quit()


func _num(value: float) -> String:
	var text := "%.3f" % value
	text = text.rstrip("0").rstrip(".")
	if text == "" or text == "-0":
		text = "0"
	return text


# ==================== 绘制参考线 ====================
func _draw() -> void:
	if _audit_mode:
		return
	var viewport_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), Color(0.05, 0.055, 0.065))

	var grid_color := Color(0.105, 0.115, 0.135)
	var x := 0.0
	while x < viewport_size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, viewport_size.y), grid_color, 1.0)
		x += 64.0
	var y := 0.0
	while y < viewport_size.y:
		draw_line(Vector2(0.0, y), Vector2(viewport_size.x, y), grid_color, 1.0)
		y += 64.0

	# 安全框
	draw_rect(Rect2(24.0, 24.0, viewport_size.x - 48.0, viewport_size.y - 48.0), Color(0.3, 0.55, 0.7, 0.3), false, 1.0)
	# 底部 HUD 参考带
	draw_rect(Rect2(0.0, viewport_size.y - 72.0, viewport_size.x, 72.0), Color(0.09, 0.11, 0.14, 0.55))
	# 准星（屏幕中心）
	var center := viewport_size * 0.5
	draw_line(center - Vector2(16.0, 0.0), center + Vector2(16.0, 0.0), Color(1, 1, 1, 0.5), 1.0)
	draw_line(center - Vector2(0.0, 16.0), center + Vector2(0.0, 16.0), Color(1, 1, 1, 0.5), 1.0)
	draw_circle(center, 2.0, Color(1, 0.85, 0.4, 0.8))

	# HUD 里 WeaponView 的锚点
	var anchor := _base_stage_pos()
	draw_line(anchor - Vector2(10.0, 0.0), anchor + Vector2(10.0, 0.0), Color(0.95, 0.8, 0.35, 0.75), 1.0)
	draw_line(anchor - Vector2(0.0, 10.0), anchor + Vector2(0.0, 10.0), Color(0.95, 0.8, 0.35, 0.75), 1.0)
	draw_arc(anchor, 5.0, 0.0, TAU, 16, Color(0.95, 0.8, 0.35, 0.75), 1.0)

	# 贴图内容框
	var content := _content_screen_rect()
	if content.size.x > 0.0 and content.size.y > 0.0:
		draw_rect(content, Color(0.25, 0.9, 1.0, 0.9), false, 2.0)
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, content.position + Vector2(0.0, -8.0),
				"内容 %.0f × %.0f px" % [content.size.x, content.size.y],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.25, 0.9, 1.0, 0.95))


# ==================== 保存自检 ====================
# 开发自检用：用真实的 .tres 文本跑一遍补丁，写到临时路径再回读，验证写回逻辑
# （不碰项目文件）。
#   godot --headless --path . res://tools/weapon_aligner.tscn -- --save-test=C:/Temp/out.tres
func _run_save_test() -> void:
	var weapon: WeaponData = null
	for candidate in _weapons:
		if candidate.id == "pistol_box_canno":
			weapon = candidate
			break
	if weapon == null:
		for candidate in _weapons:
			if candidate.sprite_frames != null:
				weapon = candidate
				break
	if weapon == null:
		print("[WeaponAligner] 保存自检失败：没有可用武器")
		return

	var original := FileAccess.get_file_as_string(weapon.resource_path)
	if original == "":
		print("[WeaponAligner] 保存自检失败：读不到 %s" % weapon.resource_path)
		return

	var offset := Vector2(12, -34)
	var scale := 0.37
	var sprite_offset := Vector2(3, -5)
	var patched := _patch_weapon_text(original, offset, scale, sprite_offset)
	print("[WeaponAligner] 保存自检：%s（%d → %d 字节）" % [
		weapon.resource_path, original.length(), patched.length()
	])
	for line in patched.split("\n"):
		if line.begins_with("screen_") or line.begins_with("sprite_offset"):
			print("  " + line)
	if original.contains("uid=") and not patched.contains("uid="):
		print("  警告：补丁里丢了 uid 行")

	# 默认值（0 / Vector2.ZERO）不应该给缺字段的 .tres 平白加行
	var no_op_path := ""
	for candidate in _weapons:
		if candidate.id == "bolt_rifle":
			no_op_path = candidate.resource_path
			break
	if no_op_path != "":
		var no_op_source := FileAccess.get_file_as_string(no_op_path)
		var no_op := _patch_weapon_text(no_op_source, Vector2.ZERO, 0.0, Vector2.ZERO)
		print("  默认值不写入（%s）：%s" % [no_op_path.get_file(),
			"通过" if no_op == no_op_source else "失败"])

	var file := FileAccess.open(_save_test_path, FileAccess.WRITE)
	if file == null:
		print("  写入临时文件失败：%s" % _save_test_path)
		return
	file.store_string(patched)
	file.close()

	var reloaded := ResourceLoader.load(_save_test_path, "", ResourceLoader.CACHE_MODE_IGNORE) as WeaponData
	if reloaded == null:
		print("  回读失败")
		return
	var same := reloaded.screen_offset.is_equal_approx(offset) \
		and is_equal_approx(reloaded.screen_scale, scale) \
		and reloaded.sprite_offset.is_equal_approx(sprite_offset)
	print("  回读：screen_offset=%s screen_scale=%.3f sprite_offset=%s → %s" % [
		reloaded.screen_offset, reloaded.screen_scale, reloaded.sprite_offset,
		"一致" if same else "不一致",
	])


# ==================== 体检模式 ====================
# 不开窗口，列出全部武器：贴图尺寸、内容框、当前占屏宽、按目标宽度反推的建议缩放。
# 导入新贴图后先跑这个，能立刻看出“透明边距太大 / 尺寸不合适 / 缺 idle”。
func _run_audit() -> void:
	var viewport_width := float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280))
	var viewport_height := float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))
	var target_width := viewport_width * DEFAULT_TARGET_WIDTH * 0.01

	print("")
	print("=== 武器贴图体检 ===")
	print("视口 %d × %d　目标内容宽 %.0f%% = %.0f px　基准缩放 %.3f" % [
		int(viewport_width), int(viewport_height), DEFAULT_TARGET_WIDTH, target_width, BASE_SCALE
	])
	print("%-24s %-11s %-15s %7s %8s %8s  %s" % ["id", "贴图", "内容框", "倍数", "占屏宽", "建议倍数", "提示"])

	var issues := 0
	for weapon in _weapons:
		var frames := weapon.sprite_frames
		if frames == null:
			print("%-24s %s" % [weapon.id, "缺少 sprite_frames"])
			issues += 1
			continue
		var texture := _first_frame_texture(frames)
		if texture == null:
			print("%-24s %s" % [weapon.id, "SpriteFrames 里没有帧"])
			issues += 1
			continue

		var bbox := _bbox_of(texture)
		var texture_size := texture.get_size()
		var multiplier := weapon.screen_scale if weapon.screen_scale > 0.0 else 1.0
		var width_px := float(bbox.size.x) * BASE_SCALE * multiplier
		var percent := width_px / maxf(viewport_width, 1.0) * 100.0
		var suggested := target_width / maxf(float(bbox.size.x) * BASE_SCALE, 0.001)

		var notes: Array[String] = []
		if not frames.has_animation(&"idle"):
			notes.append("缺 idle")
		if _has_mixed_frame_sizes(frames):
			notes.append("帧尺寸不一致")
		# 长宽两个方向都留了 40% 以上透明边距，说明这张图可以裁
		if float(bbox.size.x) < texture_size.x * 0.6 and float(bbox.size.y) < texture_size.y * 0.6:
			notes.append("透明边距大")
		if percent > 55.0:
			notes.append("占屏过大")
		elif percent < 8.0:
			notes.append("占屏过小")
		if absf(suggested - multiplier) / maxf(multiplier, 0.001) > 0.15:
			notes.append("缩放偏离目标")
		if notes.is_empty():
			notes.append("OK")
		else:
			issues += 1

		print("%-24s %-11s %-15s %7.2f %7.1f%% %8.2f  %s" % [
			weapon.id,
			"%d×%d" % [int(texture_size.x), int(texture_size.y)],
			"%d×%d" % [bbox.size.x, bbox.size.y],
			multiplier, percent, suggested,
			", ".join(notes),
		])

	print("共 %d 把武器，%d 条需要处理。" % [_weapons.size(), issues])
	print("调坐标：godot --path . res://tools/weapon_aligner.tscn （或编辑器打开 tools/weapon_aligner.tscn 按 F6）")
	print("")


func _has_mixed_frame_sizes(frames: SpriteFrames) -> bool:
	var first := Vector2i.ZERO
	for raw_anim in frames.get_animation_names():
		var anim := StringName(raw_anim)
		for index in frames.get_frame_count(anim):
			var texture := frames.get_frame_texture(anim, index)
			if texture == null:
				continue
			var frame_size := Vector2i(texture.get_size())
			if first == Vector2i.ZERO:
				first = frame_size
			elif frame_size != first:
				return true
	return false
