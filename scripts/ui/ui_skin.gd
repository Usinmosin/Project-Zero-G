class_name UiSkin

# UI 皮肤：用 CC0 贴图统一主菜单 / 基地仓库的观感。
# 贴图缺失时自动退回纯色 StyleBox，不影响功能与测试。

const MENU_BG := "res://sprites/ui/menu_background.png"
const PANEL_TEXTURE := "res://sprites/ui/panel_texture.png"


static func _texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


# 在 root 最底层插入一张铺满的背景图；返回该节点（失败返回 null）
static func add_background(root: Control, path: String = MENU_BG, opacity: float = 0.6) -> TextureRect:
	if root == null:
		return null
	var tex := _texture(path)
	if tex == null:
		return null
	var existing := root.get_node_or_null("SkinBackground") as TextureRect
	if existing != null:
		existing.texture = tex
		existing.modulate = Color(1, 1, 1, opacity)
		return existing
	var rect := TextureRect.new()
	rect.name = "SkinBackground"
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate = Color(1, 1, 1, opacity)
	root.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.move_child(rect, 0)
	return rect


# 让原来的纯色背景半透明，露出贴图
static func fade_color_rect(rect: ColorRect, alpha: float = 0.55) -> void:
	if rect == null:
		return
	var c := rect.color
	c.a = alpha
	rect.color = c


# 面板底纹：CC0 石材贴图 + 深色 tint，保证文字可读
static func panel_style(tint: Color = Color(0.26, 0.3, 0.37)) -> StyleBox:
	var tex := _texture(PANEL_TEXTURE)
	if tex == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.055, 0.065, 0.085, 0.97)
		flat.border_color = Color(0.2, 0.24, 0.3, 1.0)
		flat.set_border_width_all(1)
		flat.set_corner_radius_all(4)
		return flat
	var style := StyleBoxTexture.new()
	style.texture = tex
	style.modulate_color = Color(tint.r, tint.g, tint.b, 1.0)
	style.set_content_margin_all(2)
	return style


static func style_panel(panel: PanelContainer, tint: Color = Color(0.26, 0.3, 0.37)) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", panel_style(tint))


# ==================== 全局主题（v1.72）====================
# 深色工业科幻底：钢铁表面 + 琥珀色强调色。
# 在 UiState 启动时挂到根节点，所有 Control 自动继承；场景里显式 override 的样式仍然优先。

const COL_BG := Color(0.039, 0.051, 0.071)
const COL_SURFACE := Color(0.075, 0.094, 0.125)
const COL_SURFACE_HI := Color(0.11, 0.137, 0.176)
const COL_BORDER := Color(0.16, 0.2, 0.26)
const COL_BORDER_HI := Color(0.25, 0.32, 0.42)
const COL_ACCENT := Color(0.93, 0.65, 0.25)
const COL_TEXT := Color(0.85, 0.89, 0.94)
const COL_TEXT_DIM := Color(0.55, 0.6, 0.68)
const COL_DANGER := Color(0.88, 0.35, 0.32)


static func accent_color() -> Color:
	return COL_ACCENT


# 大标题：白字 + 温暖辉光
static func style_title(label: Label) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	label.add_theme_color_override("font_shadow_color", Color(0.85, 0.62, 0.25, 0.45))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)


# 小标题（分组名）：暗金色，和正文区分
static func style_section_title(label: Label) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", Color(0.86, 0.78, 0.62))


# ==================== 部位颜色 / 血条（HUD 人形图 + Tab 面板共用）====================

# 血量比例 → 颜色；黑肢单独用暗红
static func health_color(ratio: float, blacked: bool = false) -> Color:
	if blacked:
		return Color(0.48, 0.12, 0.14)
	if ratio > 0.6:
		return Color(0.36, 0.68, 0.45)
	elif ratio > 0.3:
		return Color(0.88, 0.7, 0.3)
	return Color(0.82, 0.3, 0.27)


# 一行部位血条：名字 + 当前/上限 + 进度条；数据用 apply_health_part_row() 刷新
static func build_health_part_row(part: Dictionary, font_size: int = 12, bar_height: int = 8, min_width: float = 0.0) -> VBoxContainer:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_width > 0.0:
		row.custom_minimum_size = Vector2(min_width, 0)
		row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var head := HBoxContainer.new()
	head.name = "Head"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.add_theme_font_size_override("font_size", font_size)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(name_label)
	var value_label := Label.new()
	value_label.name = "ValueLabel"
	value_label.add_theme_font_size_override("font_size", maxi(font_size - 1, 9))
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(value_label)
	row.add_child(head)

	var bar := ProgressBar.new()
	bar.name = "PartBar"
	bar.custom_minimum_size = Vector2(0, bar_height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", bar_bg_style())
	bar.add_theme_stylebox_override("fill", bar_fill_style(Color(0.38, 0.78, 0.48)))
	row.add_child(bar)

	apply_health_part_row(row, part)
	return row


static func apply_health_part_row(row: Control, part: Dictionary) -> void:
	if row == null or part.is_empty():
		return
	var name_label := row.get_node_or_null("Head/NameLabel") as Label
	var value_label := row.get_node_or_null("Head/ValueLabel") as Label
	var bar := row.get_node_or_null("PartBar") as ProgressBar
	if name_label == null or value_label == null or bar == null:
		return
	var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
	name_label.text = str(part.get("name", "部位"))

	if bool(part.get("blacked", false)):
		name_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
		value_label.text = "黑肢"
		value_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35, 0.95))
		bar.max_value = 1.0
		bar.value = 0.0
		if fill != null:
			fill.bg_color = Color(0.35, 0.1, 0.1)
		return

	var maximum := maxf(float(part.get("max", 1.0)), 1.0)
	var current := clampf(float(part.get("current", 0.0)), 0.0, maximum)
	var ratio := current / maximum
	name_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.92))
	value_label.text = "%d / %d" % [int(ceil(current)), int(ceil(maximum))]
	value_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	bar.max_value = maximum
	bar.value = current
	if fill != null:
		fill.bg_color = health_color(ratio)


# 通用深色卡片
static func card_style(border: Color = COL_BORDER, radius: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_SURFACE
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


# 进度条底
static func bar_bg_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.03, 0.045, 0.92)
	s.border_color = COL_BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	return s


# 进度条填充
static func bar_fill_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(3)
	return s


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16

	# ---------- 按钮 ----------
	var btn_normal := _box(COL_SURFACE, COL_BORDER, 4, 10, 6)
	var btn_hover := _box(COL_SURFACE_HI, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.85), 4, 10, 6)
	var btn_pressed := _box(COL_BG, COL_ACCENT, 4, 10, 6)
	var btn_disabled := _box(Color(0.06, 0.075, 0.095), Color(0.12, 0.15, 0.19), 4, 10, 6)
	var btn_focus := _box(Color(0, 0, 0, 0), Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.55), 4, 10, 6)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBox = btn_normal
		match state:
			"hover": style = btn_hover
			"pressed": style = btn_pressed
			"disabled": style = btn_disabled
			"focus": style = btn_focus
		t.set_stylebox(state, "Button", style)
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", COL_ACCENT)
	t.set_color("font_disabled_color", "Button", COL_TEXT_DIM)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font_size("font_size", "Button", 16)

	# ---------- 面板 ----------
	var panel := _box(Color(0.043, 0.055, 0.075, 0.98), COL_BORDER, 6, 2, 2)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 6
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PopupPanel", panel)

	# ---------- 进度条 ----------
	t.set_stylebox("background", "ProgressBar", bar_bg_style())
	t.set_stylebox("fill", "ProgressBar", bar_fill_style(COL_ACCENT))
	t.set_color("font_color", "ProgressBar", COL_TEXT)
	t.set_font_size("font_size", "ProgressBar", 12)

	# ---------- 列表 ----------
	var list_panel := _box(Color(0.028, 0.037, 0.05), COL_BORDER, 4, 3, 3)
	t.set_stylebox("panel", "ItemList", list_panel)
	t.set_stylebox("focus", "ItemList", _box(Color(0, 0, 0, 0), COL_BORDER, 4, 0, 0))
	t.set_stylebox("cursor", "ItemList", _box(Color(0.16, 0.2, 0.26, 0.35), COL_BORDER, 3, 0, 0))
	t.set_stylebox("cursor_unfocused", "ItemList", _box(Color(0.12, 0.15, 0.2, 0.25), Color(0, 0, 0, 0), 3, 0, 0))
	var selected := _box(Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.16), COL_ACCENT, 3, 0, 0)
	t.set_stylebox("selected", "ItemList", selected)
	t.set_stylebox("selected_focus", "ItemList", selected)
	t.set_color("font_color", "ItemList", COL_TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("guide_color", "ItemList", Color(1, 1, 1, 0.06))
	t.set_font_size("font_size", "ItemList", 15)

	# ---------- 下拉 / 输入 ----------
	var edit := _box(Color(0.03, 0.04, 0.055), COL_BORDER, 4, 8, 5)
	var edit_focus := _box(Color(0.03, 0.04, 0.055), COL_ACCENT, 4, 8, 5)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit_focus)
	t.set_stylebox("read_only", "LineEdit", edit)
	t.set_color("font_color", "LineEdit", COL_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(COL_TEXT_DIM.r, COL_TEXT_DIM.g, COL_TEXT_DIM.b, 0.6))
	t.set_color("caret_color", "LineEdit", COL_ACCENT)

	# ---------- 弹出菜单 ----------
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.05, 0.065, 0.09, 0.99), COL_BORDER_HI, 4, 4, 4))
	t.set_stylebox("hover", "PopupMenu", _box(Color(0.14, 0.17, 0.22), COL_ACCENT, 3, 4, 2))
	t.set_color("font_color", "PopupMenu", COL_TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_disabled_color", "PopupMenu", COL_TEXT_DIM)
	t.set_stylebox("separator", "PopupMenu", _separator_style())
	t.set_constant("v_separation", "PopupMenu", 6)
	t.set_constant("item_start_padding", "PopupMenu", 10)
	t.set_constant("item_end_padding", "PopupMenu", 10)

	# ---------- 滚动条 ----------
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0))
	t.set_stylebox("scroll", "HScrollBar", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0))
	var grabber := _box(COL_SURFACE_HI, COL_BORDER, 3, 0, 0)
	var grabber_hi := _box(Color(0.16, 0.2, 0.26), COL_ACCENT, 3, 0, 0)
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("grabber", bar, grabber)
		t.set_stylebox("grabber_highlight", bar, grabber_hi)
		t.set_stylebox("grabber_pressed", bar, grabber_hi)

	# ---------- 滑条 ----------
	var slider_bg := _box(Color(0.02, 0.03, 0.045), COL_BORDER, 2, 0, 0)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	var slider_fill := _box(COL_ACCENT, COL_ACCENT, 2, 0, 0)
	slider_fill.content_margin_top = 3
	slider_fill.content_margin_bottom = 3
	for slider in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", slider, slider_bg)
		t.set_stylebox("grabber_area", slider, slider_fill)
		t.set_stylebox("grabber_area_highlight", slider, slider_fill)

	# ---------- 复选框图标（默认主题的深色图标在深底上看不清）----------
	for icon_name in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		var is_checked: bool = str(icon_name).begins_with("checked")
		var is_disabled: bool = str(icon_name).ends_with("disabled")
		t.set_icon(icon_name, "CheckBox", _checkbox_icon(is_checked, is_disabled))
	# 单选按钮复用同一套方块图标
	for icon_name in ["radio_checked", "radio_unchecked", "radio_checked_disabled", "radio_unchecked_disabled"]:
		var is_checked: bool = str(icon_name).begins_with("radio_checked")
		var is_disabled: bool = str(icon_name).ends_with("disabled")
		t.set_icon(icon_name, "CheckBox", _checkbox_icon(is_checked, is_disabled))
		t.set_icon(icon_name, "CheckButton", _checkbox_icon(is_checked, is_disabled))

	# ---------- 其它 ----------
	t.set_stylebox("separator", "HSeparator", _separator_style())
	t.set_stylebox("separator", "VSeparator", _separator_style())
	t.set_color("font_color", "Label", COL_TEXT)
	# 复选框本身不要按钮底：只显示图标 + 文字
	var check_clear := _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3, 4, 2)
	check_clear.set_border_width_all(0)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "CheckBox", check_clear)
	t.set_color("font_color", "CheckBox", COL_TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", COL_ACCENT)
	t.set_color("font_color", "TooltipLabel", COL_TEXT)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.04, 0.05, 0.07, 0.98), COL_BORDER_HI, 4, 8, 6))
	t.set_font_size("font_size", "TooltipLabel", 13)

	return t


static func _box(bg: Color, border: Color, radius: int, hm: int, vm: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = hm
	s.content_margin_right = hm
	s.content_margin_top = vm
	s.content_margin_bottom = vm
	return s


static func _separator_style() -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.9)
	s.thickness = 1
	return s


# 18×18 复选框：优先用 sprites/ui 下的 PNG，缺失时运行时画一张
static func _checkbox_icon(checked: bool, disabled: bool = false) -> Texture2D:
	var path := "res://sprites/ui/checkbox_%s%s.png" % [
		"checked" if checked else "unchecked",
		"_disabled" if disabled else "",
	]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bg := Color(0.93, 0.65, 0.25, 1.0) if checked else Color(0.052, 0.066, 0.086, 1.0)
	var border := Color(0.2, 0.24, 0.3, 1.0) if disabled else Color(0.32, 0.39, 0.49, 1.0)
	img.fill(bg)
	for x in range(s):
		img.set_pixel(x, 0, border)
		img.set_pixel(x, s - 1, border)
	for y in range(s):
		img.set_pixel(0, y, border)
		img.set_pixel(s - 1, y, border)
	if checked:
		var ink := Color(0.08, 0.07, 0.05, 1.0)
		for i in range(5):
			img.set_pixel(4 + i, 9 + i, ink)
			img.set_pixel(4 + i, 10 + i, ink)
		for i in range(7):
			img.set_pixel(8 + i, 13 - i, ink)
			img.set_pixel(8 + i, 12 - i, ink)
	return ImageTexture.create_from_image(img)
