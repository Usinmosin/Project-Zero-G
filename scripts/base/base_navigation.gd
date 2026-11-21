class_name BaseNavigation
extends RefCounted

# 基地顶栏/设施入口与退出。


static func on_facility_selected(p, id: int) -> void:
	match id:
		0:
			p._character_panel.open()
		1:
			p._medical_terminal.open()
		2:
			p._workstation.open()
		3:
			p._music_panel.open()


static func on_merchant_pressed(p) -> void:
	p._merchant_panel.open()


static func on_merchant_changed(p) -> void:
	p._dirty = true
	p._refresh_header()


static func on_merchant_closed(p) -> void:
	p._refresh_all()
	p._set_status("商人面板已关闭：买卖与好感度会在出击/退出时保存。")


static func on_settings_pressed(p) -> void:
	p._settings_menu.show()


static func on_settings_back(p) -> void:
	p._settings_menu.hide()


static func on_quit_pressed(p) -> void:
	p._flush_save()
	p.get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	SceneManager.change_scene("res://scenes/ui/main_menu.tscn")
