class_name WeaponAttachmentView
extends Node

# 配件安装/卸载后的表现刷新：人机功效手感、2D 配件覆盖层、HUD 弹匣数。
# 只读 WeaponContext，不碰槽位和换弹状态。

var _c = null
var _ctx: WeaponContext = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context


func on_attachments_changed() -> void:
	if _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	if _ctx.weapon_view != null and _ctx.weapon_view.has_method("set_handling"):
		var mods := SkillEffectService.weapon_modifiers(_ctx.data, _ctx.state, _ctx.owner_body)
		var sway_mult := float(mods.get("totals", {}).get("sway", 1.0))
		_ctx.weapon_view.set_handling(AttachmentService.get_effective_ergonomics(_ctx.data, _ctx.state), sway_mult)
	refresh_overlay()
	if _c != null:
		_c.ammo_changed.emit(_ctx.state.magazine_ammo, _ctx.capacity())


func refresh_overlay() -> void:
	if _ctx == null or _ctx.weapon_view == null or _ctx.data == null:
		return
	var visuals: Array[AttachmentVisualData] = []
	for att in AttachmentService.get_installed(_ctx.state):
		var visual := att.get_visual_for_weapon(_ctx.data.id)
		if visual != null:
			visuals.append(visual)
	if _ctx.weapon_view.has_method("set_attachment_visuals"):
		_ctx.weapon_view.set_attachment_visuals(visuals)
	elif _ctx.weapon_view.has_method("set_attachment_overlay"):
		# 兼容旧 WeaponView：只显示第一张静态图
		_ctx.weapon_view.set_attachment_overlay(visuals[0].texture if not visuals.is_empty() else null)
