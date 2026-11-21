class_name InventoryInfoOverlay
extends RefCounted

# 背包二级信息浮层：技能 / 改造 / 日志。
# 浮层节点仍挂在 InventoryPanel 下，字段也由面板持有，保持旧测试和外部访问兼容。


static func build(p) -> void:
	var overlay := Control.new()
	overlay.name = "InfoOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	p.add_child(overlay)
	p._info_overlay = overlay

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 500)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.075, 0.99)
	style.border_color = Color(0.28, 0.33, 0.42, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	p._info_title = Label.new()
	p._info_title.add_theme_font_size_override("font_size", 20)
	head.add_child(p._info_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(72, 28)
	close_button.pressed.connect(p._close_info_page)
	head.add_child(close_button)

	box.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	p._info_host = VBoxContainer.new()
	p._info_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p._info_host.add_theme_constant_override("separation", 3)
	scroll.add_child(p._info_host)

	p._skills_box = make_page(p, "技能")
	p._mods_box = make_page(p, "改造情况")
	p._log_box = make_page(p, "日志")


static func make_page(p, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = title
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.visible = false
	p._info_host.add_child(box)
	return box


static func open(p, page: String) -> void:
	if p._info_overlay == null:
		return
	p._info_page = page
	p._refresh_tabs()
	match page:
		"skills":
			p._info_title.text = "技能"
		"body":
			p._info_title.text = "改造情况"
		"log":
			p._info_title.text = "日志"
	p._info_overlay.visible = true


static func close(p) -> void:
	if p._info_overlay != null:
		p._info_overlay.visible = false
	p._info_page = ""
