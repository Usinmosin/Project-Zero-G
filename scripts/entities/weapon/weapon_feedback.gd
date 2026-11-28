class_name WeaponFeedback
extends Node

# 开火/换弹的表现副作用：音效、视图动作、抛壳、拉栓。
# 逻辑组件只调用这里，不再直接操作音源和 WeaponView。

var _c = null
var _ctx: WeaponContext = null


func setup(controller, context: WeaponContext) -> void:
	_c = controller
	_ctx = context


func on_shot(data: WeaponData, shots: int) -> void:
	if _ctx == null or data == null:
		return
	if data.shoot_sound != null and _ctx.shoot_player != null:
		_ctx.shoot_player.stream = data.shoot_sound
		_ctx.shoot_player.play()
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_fire()
	_flash_muzzle(data)
	for i in range(shots):
		schedule_shell_drop()
	schedule_bolt_action()


# 枪口火光：挂在 MuzzlePoint 上的点光，开火瞬间照亮近处环境
func _flash_muzzle(data: WeaponData) -> void:
	if _ctx.muzzle == null or data.muzzle_flash_energy <= 0.0:
		return
	var light := _ctx.muzzle.get_node_or_null("MuzzleFlashLight") as MuzzleFlashLight
	if light == null:
		light = MuzzleFlashLight.new()
		light.name = "MuzzleFlashLight"
		_ctx.muzzle.add_child(light)
	light.flash(data.muzzle_flash_energy, data.muzzle_flash_range, data.muzzle_flash_color, data.muzzle_flash_decay)


func on_melee(data: WeaponData) -> void:
	if _ctx == null or _ctx.weapon_view == null or data == null:
		return
	_ctx.weapon_view.kick_recoil(3.0)
	if data.sprite_frames != null:
		_ctx.weapon_view.play_fire()


func play_reload_sound() -> void:
	if _ctx == null or _ctx.reload_player == null or _ctx.data == null or _ctx.data.reload_sound == null:
		return
	_ctx.reload_player.stream = _ctx.data.reload_sound
	_ctx.reload_player.play()


func schedule_shell_drop() -> void:
	if _c == null or _ctx == null or _ctx.shell_drop_player == null or _ctx.shell_drop_player.stream == null:
		return
	var delay: float = _c.shell_drop_delay + randf_range(-_c.shell_drop_delay_variance, _c.shell_drop_delay_variance)
	get_tree().create_timer(delay).timeout.connect(
		func():
			if is_instance_valid(_ctx.shell_drop_player):
				_ctx.shell_drop_player.play()
	)


func schedule_bolt_action() -> void:
	if _ctx == null or _ctx.data == null or not _ctx.data.bolt_action or _ctx.data.bolt_sound == null:
		return
	var sound: AudioStream = _ctx.data.bolt_sound
	get_tree().create_timer(0.28).timeout.connect(
		func():
			if is_instance_valid(_ctx.bolt_player) and sound != null:
				_ctx.bolt_player.stream = sound
				_ctx.bolt_player.play()
	)
