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
