class_name PlayerBionics
extends Node

# 玩家仿生模块运行时：电力、被动系数、主动技能（P1：肾上腺素泵）。
# 安装规则/容量在 BionicService；这里只管局内生效与输入。

const ABILITY_ADRENALINE := "adrenaline"
const WEAKNESS_SECONDS := 6.0
const WEAKNESS_MOVE_MULT := 0.85
const WEAKNESS_SPREAD_MULT := 1.2

var _player: Node = null
var _mods: Array[BodyModifierData] = []
var _power := 0.0
var _capacity := 0.0
var _cooldowns: Dictionary = {}     # cbm_id -> 可再次使用的时间
var _adrenaline_until := 0.0
var _adrenaline_active := false
var _weak_until := 0.0


func setup(player: Node) -> void:
	_player = player
	reload_from_profile()


func reload_from_profile() -> void:
	_mods.clear()
	if GameState.profile != null:
		for id in GameState.profile.body_modifications:
			var mod := ContentRegistry.get_body_mod(id)
			if mod != null and mod.is_bionic:
				_mods.append(mod)
	_capacity = BionicService.capacity_kj(GameState.profile)
	_power = BionicService.power_kj(GameState.profile)


func _process(delta: float) -> void:
	if GameState.profile == null:
		return
	var now := _now()
	# 被动常开耗电（W = J/s，换算成 kJ）
	var drain_kj := 0.0
	for mod in _mods:
		drain_kj += maxf(mod.passive_drain_w, 0.0) * delta / 1000.0
	if drain_kj > 0.0:
		_spend(drain_kj)

	if _adrenaline_active and now >= _adrenaline_until:
		_adrenaline_active = false
		_weak_until = now + WEAKNESS_SECONDS
	GameState.profile.bionic_power_kj = _power


# ==================== 被动系数 ====================
func move_multiplier() -> float:
	var mult := 1.0
	for mod in _mods:
		mult *= maxf(mod.move_speed_multiplier, 0.01)
	if _weak_active():
		mult *= WEAKNESS_MOVE_MULT
	return mult


func spread_multiplier() -> float:
	var mult := 1.0
	for mod in _mods:
		mult *= clampf(mod.spread_multiplier, 0.1, 10.0)
	if _weak_active():
		mult *= WEAKNESS_SPREAD_MULT
	return mult


func recoil_multiplier() -> float:
	var mult := 1.0
	for mod in _mods:
		mult *= clampf(mod.recoil_multiplier, 0.1, 10.0)
	return mult


func melee_multiplier() -> float:
	var mult := 1.0
	for mod in _mods:
		mult *= maxf(mod.melee_damage_multiplier, 0.01)
	if _adrenaline_active:
		mult *= 1.2
	return mult


func modifier(kind: String) -> float:
	match kind:
		"spread": return spread_multiplier()
		"recoil": return recoil_multiplier()
		"move": return move_multiplier()
		"melee": return melee_multiplier()
	return 1.0


# ==================== 主动技能 ====================
func infinite_stamina() -> bool:
	return _adrenaline_active


func active_abilities() -> Array:
	var out: Array = []
	for mod in _mods:
		if mod.active_ability_id != "":
			out.append(mod)
	return out


func activate_hotkey(hotkey: int) -> bool:
	for mod in _mods:
		if mod.active_ability_id != "" and mod.active_hotkey == hotkey and _activate(mod):
			return true
	if hotkey <= 0:
		for mod in _mods:
			if mod.active_ability_id != "" and _activate(mod):
				return true
	return false


func activate_ability(ability_id: String) -> bool:
	for mod in _mods:
		if mod.active_ability_id == ability_id and _activate(mod):
			return true
	return false


func _activate(mod: BodyModifierData) -> bool:
	if mod == null or not _is_ready(mod):
		return false
	if _power < mod.active_power_cost_kj:
		return false
	_spend(mod.active_power_cost_kj)
	_cooldowns[mod.id] = _now() + maxf(mod.active_cooldown_s, 0.0)
	if mod.active_ability_id == ABILITY_ADRENALINE:
		_adrenaline_active = true
		_adrenaline_until = _now() + maxf(mod.active_duration_s, 1.0)
	return true


func _is_ready(mod: BodyModifierData) -> bool:
	if mod == null:
		return false
	var ready_at := float(_cooldowns.get(mod.id, 0.0))
	return _now() >= ready_at


func cooldown_left(mod: BodyModifierData) -> float:
	if mod == null:
		return 0.0
	return maxf(float(_cooldowns.get(mod.id, 0.0)) - _now(), 0.0)


func power() -> float:
	return _power


func capacity() -> float:
	return _capacity


func _spend(kj: float) -> void:
	_power = clampf(_power - maxf(kj, 0.0), 0.0, _capacity)
	if GameState.profile != null:
		GameState.profile.bionic_power_kj = _power


func _weak_active() -> bool:
	return _now() < _weak_until


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_V:
			activate_hotkey(0)
			get_viewport().set_input_as_handled()
			return
		if key.keycode >= KEY_1 and key.keycode <= KEY_9:
			var hotkey := int(key.keycode) - int(KEY_1) + 1
			if activate_hotkey(hotkey):
				get_viewport().set_input_as_handled()
