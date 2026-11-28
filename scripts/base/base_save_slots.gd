class_name BaseSaveSlots
extends RefCounted

# 基地存档栏位入口：保存/读取。


static func on_save_pressed(p) -> void:
	p._flush_save()
	p._save_panel.open("存档管理 · 基地")


static func on_save_slot(p, slot: int) -> void:
	if GameState.profile == null:
		return
	# 先把当前战役状态复制到目标栏位，再切 active_slot；
	# 否则 _flush_save 里的刷新会先给新栏位建一份空战役。
	TurnService.save_campaign_to_slot(slot)
	if p._flush_save(slot):
		p._set_status("已保存到栏位 %d。" % (slot + 1))
	else:
		p._set_status("保存失败：无法写入栏位 %d。" % (slot + 1))
	p._save_panel.refresh()


static func on_load_slot(p, slot: int) -> void:
	var loaded: Profile = SaveSystem.load_profile(slot)
	if loaded == null:
		p._set_status("栏位 %d 没有存档。" % (slot + 1))
		return
	GameState.profile = loaded
	p._active_slot = slot
	GameState.active_save_slot = slot
	TurnService.reload_for_slot(slot)
	p._dirty = false
	p._reload_backpack_from_profile()
	p._refresh_map_list()
	p._refresh_all()
	p._save_panel.refresh()
	p._set_status("已读取栏位 %d 的存档。" % (slot + 1))
