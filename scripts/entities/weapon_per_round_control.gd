class_name WeaponPerRoundControl
extends Node

# 逐发装填状态机：只负责“每发计时 + 逐发装填”，不处理普通/两段式换弹。
# 计时器在组件内部，换弹总状态在 WeaponReloadCoordinator。

var _c = null
var _ctx: WeaponContext = null
var _r: WeaponReloadCoordinator = null

var active := false
var timer := 0.0
var total := 0
var done := 0


func setup(controller, context: WeaponContext = null, coordinator: WeaponReloadCoordinator = null) -> void:
	_c = controller
	_ctx = context
	_r = coordinator


func start(ammo_id: String) -> void:
	if _r == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	_r.state = 1
	_r.two_stage = false
	active = true
	_ctx.state.loaded_ammo_id = _ctx.state.loaded_ammo_id if _ctx.state.loaded_ammo_id != "" else ammo_id
	_ctx.state.preferred_ammo_id = ammo_id
	var capacity: int = _ctx.capacity()
	total = mini(capacity - _ctx.state.magazine_ammo, _ctx.count_inventory_ammo(ammo_id))
	done = 0
	timer = _r.per_round_step_time()
	_ctx.state.reload_stage = 0
	_ctx.state.reload_stage_remaining = 0.0
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_reload(timer, _r.anim_or_empty(_ctx.data.per_round_animation))
	_play_sound()


func tick(delta: float) -> void:
	if not active or _r == null or _ctx == null:
		return
	timer -= delta
	if timer > 0.0:
		return
	if not _load_one_round():
		_r.finish()
		return
	var capacity: int = _ctx.capacity()
	var ammo_id: String = _ctx.state.preferred_ammo_id
	var reserve: int = _ctx.count_inventory_ammo(ammo_id) if ammo_id != "" else 0
	if _ctx.state.magazine_ammo >= capacity or reserve <= 0 or done >= total:
		_r.finish()
		return
	timer = _r.per_round_step_time()
	if _ctx.weapon_view != null:
		_ctx.weapon_view.play_reload(timer, _r.anim_or_empty(_ctx.data.per_round_animation))
	_play_sound()


func cancel() -> void:
	if not active or _r == null:
		return
	active = false
	timer = 0.0
	total = 0
	done = 0
	_r.state = 0
	if _ctx != null and _ctx.weapon_view != null:
		_ctx.weapon_view.play_idle()


func reset() -> void:
	active = false
	timer = 0.0
	total = 0
	done = 0


func is_active() -> bool:
	return active and _r != null and _r.state == 1


func progress() -> Dictionary:
	if _r == null:
		return {}
	var step: float = _r.per_round_step_time()
	var step_progress := clampf(1.0 - timer / maxf(step, 0.01), 0.0, 1.0)
	var total_rounds := maxi(total, 1)
	return {
		"active": true, "mode": "per_round", "two_stage": false, "stage": 0,
		"stage_progress": step_progress,
		"overall": clampf((float(done) + step_progress) / float(total_rounds), 0.0, 1.0),
		"split": 1.0,
		"rounds_total": total_rounds, "rounds_done": done,
	}


func _load_one_round() -> bool:
	if _ctx == null or _ctx.data == null or _ctx.state == null:
		return false
	var ammo_id: String = _ctx.state.preferred_ammo_id
	if ammo_id == "":
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_ctx.data.caliber)
	if _ctx.inventory == null:
		return false
	if ammo_id == "" or not _ctx.inventory.remove_item(ammo_id, 1):
		return false
	_ctx.state.magazine_ammo += 1
	if _ctx.state.loaded_ammo_id == "":
		_ctx.state.loaded_ammo_id = ammo_id
	done += 1
	_c.ammo_changed.emit(_ctx.state.magazine_ammo, _ctx.capacity())
	return true


func _play_sound() -> void:
	if _ctx == null or _ctx.data == null:
		return
	var sound: AudioStream = _ctx.data.per_round_sound
	if sound == null:
		sound = _ctx.data.reload_sound
	if sound != null and _ctx.reload_player != null:
		_ctx.reload_player.stream = sound
		_ctx.reload_player.play()
