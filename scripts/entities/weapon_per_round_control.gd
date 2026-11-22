class_name WeaponPerRoundControl
extends Node

# 逐发装填状态机：只负责“每发计时 + 逐发装填”，不处理普通/两段式换弹。
# 由 WeaponController 在 _ready 时创建并 setup(self)。


var _c = null
var active := false
var timer := 0.0
var total := 0
var done := 0


func setup(controller, _context = null) -> void:
	_c = controller


func start(ammo_id: String) -> void:
	if _c == null or _c._current_data == null or _c._current_state == null:
		return
	_c._state = _c.State.RELOADING
	_c._reload_is_two_stage = false
	active = true
	_c._current_state.loaded_ammo_id = _c._current_state.loaded_ammo_id if _c._current_state.loaded_ammo_id != "" else ammo_id
	_c._current_state.preferred_ammo_id = ammo_id
	var capacity: int = AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state)
	total = mini(capacity - _c._current_state.magazine_ammo, _c.count_inventory_ammo(ammo_id))
	done = 0
	timer = _c._per_round_step_time()
	_c._current_state.reload_stage = 0
	_c._current_state.reload_stage_remaining = 0.0
	if _c._weapon_view != null:
		_c._weapon_view.play_reload(timer, _c._reload_anim_or_empty(_c._current_data.per_round_animation))
	_play_sound()


func tick(delta: float) -> void:
	if not active or _c == null:
		return
	timer -= delta
	if timer > 0.0:
		return
	if not _load_one_round():
		_c._finish_reload()
		return
	var capacity: int = AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state)
	var ammo_id: String = _c._current_state.preferred_ammo_id
	var reserve: int = _c.count_inventory_ammo(ammo_id) if ammo_id != "" else 0
	if _c._current_state.magazine_ammo >= capacity or reserve <= 0 or done >= total:
		_c._finish_reload()
		return
	timer = _c._per_round_step_time()
	if _c._weapon_view != null:
		_c._weapon_view.play_reload(timer, _c._reload_anim_or_empty(_c._current_data.per_round_animation))
	_play_sound()


func cancel() -> void:
	if not active or _c == null:
		return
	active = false
	timer = 0.0
	total = 0
	done = 0
	_c._state = _c.State.IDLE
	if _c._weapon_view != null:
		_c._weapon_view.play_idle()


func reset() -> void:
	active = false
	timer = 0.0
	total = 0
	done = 0


func is_active() -> bool:
	return active and _c != null and _c._state == _c.State.RELOADING


func progress() -> Dictionary:
	if _c == null:
		return {}
	var step: float = _c._per_round_step_time()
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
	if _c == null or _c._current_data == null or _c._current_state == null:
		return false
	var ammo_id: String = _c._current_state.preferred_ammo_id
	if ammo_id == "":
		ammo_id = ContentRegistry.find_ammo_id_for_caliber(_c._current_data.caliber)
	var player: Node = _c.get_parent()
	if player == null or player.inventory == null:
		return false
	if ammo_id == "" or not player.inventory.remove_item(ammo_id, 1):
		return false
	_c._current_state.magazine_ammo += 1
	if _c._current_state.loaded_ammo_id == "":
		_c._current_state.loaded_ammo_id = ammo_id
	done += 1
	_c.ammo_changed.emit(_c._current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state))
	return true


func _play_sound() -> void:
	if _c == null:
		return
	var sound: AudioStream = _c._current_data.per_round_sound
	if sound == null:
		sound = _c._current_data.reload_sound
	if sound != null and _c._reload_player != null:
		_c._reload_player.stream = sound
		_c._reload_player.play()
