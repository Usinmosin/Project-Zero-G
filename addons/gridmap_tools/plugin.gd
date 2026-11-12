@tool
extends EditorPlugin

# ==================== GridMap Tools 编辑器插件 ====================
# 右侧 “GridMap 工具” 停靠面板：
#   1. 从调色板场景（Node3D + MeshInstance3D）生成 MeshLibrary（.tres）
#   2. 一键打开 GridMap 地图模板场景
# 详细用法见 docs/GridMap 地图制作指南.md

const Builder := preload("res://addons/gridmap_tools/mesh_library_builder.gd")
const TEMPLATE_SCENE := "res://scenes/map_kit/gridmap_template.tscn"

var _dock: VBoxContainer
var _palette_edit: LineEdit
var _output_edit: LineEdit
var _log: RichTextLabel


func _enter_tree() -> void:
	_dock = _build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _build_dock() -> VBoxContainer:
	var dock := VBoxContainer.new()
	dock.name = "GridMapTools"
	dock.custom_minimum_size = Vector2(300, 0)
	dock.add_theme_constant_override("separation", 6)

	var title := Label.new()
	title.text = "GridMap 地图工具"
	title.add_theme_font_size_override("font_size", 16)
	dock.add_child(title)

	var hint := Label.new()
	hint.text = "调色板场景里每个 MeshInstance3D = 一个图块"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	dock.add_child(hint)

	# ---------- 调色板场景 ----------
	dock.add_child(_make_label("调色板场景（.tscn）"))
	var palette_row := HBoxContainer.new()
	_palette_edit = LineEdit.new()
	_palette_edit.text = Builder.DEFAULT_PALETTE
	_palette_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_row.add_child(_palette_edit)

	var palette_browse := Button.new()
	palette_browse.text = "浏览"
	palette_row.add_child(palette_browse)
	dock.add_child(palette_row)

	# ---------- 输出 MeshLibrary ----------
	dock.add_child(_make_label("输出 MeshLibrary（.tres）"))
	var output_row := HBoxContainer.new()
	_output_edit = LineEdit.new()
	_output_edit.text = Builder.DEFAULT_OUTPUT
	_output_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	output_row.add_child(_output_edit)

	var output_browse := Button.new()
	output_browse.text = "浏览"
	output_row.add_child(output_browse)
	dock.add_child(output_row)

	# ---------- 操作按钮 ----------
	var generate_btn := Button.new()
	generate_btn.text = "① 从调色板生成 MeshLibrary"
	generate_btn.pressed.connect(_on_generate_pressed)
	dock.add_child(generate_btn)

	var template_btn := Button.new()
	template_btn.text = "② 打开 GridMap 地图模板"
	template_btn.pressed.connect(_on_open_template_pressed)
	dock.add_child(template_btn)

	# ---------- 日志 ----------
	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 180)
	_log.scroll_following = true
	_log.bbcode_enabled = false
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dock.add_child(_log)

	# ---------- 文件选择框 ----------
	var palette_dialog := EditorFileDialog.new()
	palette_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	palette_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	palette_dialog.title = "选择调色板场景"
	palette_dialog.add_filter("*.tscn", "Godot 场景")
	palette_dialog.file_selected.connect(func(path: String) -> void: _palette_edit.text = path)
	dock.add_child(palette_dialog)
	palette_browse.pressed.connect(func() -> void: palette_dialog.popup_centered(Vector2i(760, 520)))

	var output_dialog := EditorFileDialog.new()
	output_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	output_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	output_dialog.title = "保存 MeshLibrary"
	output_dialog.add_filter("*.tres", "Godot 资源")
	output_dialog.file_selected.connect(func(path: String) -> void: _output_edit.text = path)
	dock.add_child(output_dialog)
	output_browse.pressed.connect(func() -> void: output_dialog.popup_centered(Vector2i(760, 520)))

	return dock


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	return label


func _on_generate_pressed() -> void:
	if _palette_edit.text.strip_edges() == "" or _output_edit.text.strip_edges() == "":
		_log.append_text("✗ 请先填写调色板场景和输出路径\n")
		return
	_log.clear()
	_log.append_text("开始生成……\n")
	for line in Builder.build_from_scene(_palette_edit.text.strip_edges(), _output_edit.text.strip_edges()):
		_log.append_text(line + "\n")
	print("[GridMap Tools] 生成完成：", _output_edit.text)


func _on_open_template_pressed() -> void:
	if ResourceLoader.exists(TEMPLATE_SCENE):
		EditorInterface.open_scene_from_path(TEMPLATE_SCENE)
	else:
		_log.append_text("✗ 模板场景不存在：" + TEMPLATE_SCENE + "\n")
