extends Node

# 回合制战役服务：回合、区域补给/警戒、回合效果、保险理赔。
# 状态单独存 campaign_<slot>.json；死亡回滚 Profile 时不会把世界倒回去。

const AREA_PROFILES := {
	"map_graybox": {
		"label": "生活区",
		"supply": 40.0, "pressure": 20.0,
		"supply_growth": 14.0, "pressure_growth": -2.0,
		"supply_cap": 70.0, "pressure_floor": 10.0,
	},
	"map_z_1": {
		"label": "武装区",
		"supply": 35.0, "pressure": 45.0,
		"supply_growth": 6.0, "pressure_growth": 10.0,
		"supply_cap": 100.0, "pressure_floor": 0.0,
	},
	"map_life_1": {
		"label": "生活区",
		"supply": 45.0, "pressure": 15.0,
		"supply_growth": 15.0, "pressure_growth": -3.0,
		"supply_cap": 75.0, "pressure_floor": 10.0,
	},
	"map_depot_1": {
		"label": "仓库区",
		"supply": 38.0, "pressure": 32.0,
		"supply_growth": 9.0, "pressure_growth": 6.0,
		"supply_cap": 95.0, "pressure_floor": 0.0,
	},
}
const DEFAULT_AREA := {
	"label": "区域",
	"supply": 40.0, "pressure": 30.0,
	"supply_growth": 8.0, "pressure_growth": 5.0,
	"supply_cap": 100.0, "pressure_floor": 0.0,
}

const EFFECT_DEFS := {
	"post_op_weakness": {
		"display_name": "术后虚弱",
		"duration": 1,
		"tick_on_wait": true,
		"stack_mode": "refresh",
		"decay_mode": "linear",
		"decay_factor": 0.5,
		"decay_steps": [1.0, 0.6, 0.3],
		"modifiers": {
			"max_health_mult": 0.85,
			"stamina_max_mult": 0.80,
			"spread_mult": 1.15,
		},
	},
}

const INSURANCE_BASE_TURNS := 3

var campaign: CampaignState = null
var pending_insurance: Array[String] = []
var _slot: int = -1
var _policy: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_ensure_campaign")


# ==================== 状态 ====================

func _ensure_campaign() -> void:
	var slot: int = GameState.active_save_slot if GameState != null else 0
	if campaign != null and _slot == slot:
		return
	_slot = slot
	campaign = SaveSystem.load_campaign(slot)
	if campaign == null:
		campaign = _create_campaign()
	_ensure_areas()
	pending_insurance.clear()
	_policy.clear()
	if not SaveSystem.has_campaign(slot):
		SaveSystem.save_campaign(campaign, slot)


func _create_campaign() -> CampaignState:
	var c := CampaignState.new()
	c.turn = 1
	for map in ContentRegistry.all_maps():
		if map != null and map.id != "":
			c.areas[map.id] = _new_area(map.id)
	if c.areas.is_empty():
		c.areas["map_graybox"] = _new_area("map_graybox")
	return c


func _ensure_areas() -> void:
	if campaign == null:
		return
	for map in ContentRegistry.all_maps():
		if map != null and map.id != "" and not campaign.areas.has(map.id):
			campaign.areas[map.id] = _new_area(map.id)
	for map_id in AREA_PROFILES.keys():
		if not campaign.areas.has(map_id):
			campaign.areas[map_id] = _new_area(map_id)


func _new_area(map_id: String) -> Dictionary:
	var preset: Dictionary = AREA_PROFILES.get(map_id, DEFAULT_AREA)
	var area := preset.duplicate(true)
	area["map_id"] = map_id
	area["last_raid_turn"] = 0
	return area


func get_turn() -> int:
	_ensure_campaign()
	return campaign.turn if campaign != null else 1


func get_area(map_id: String) -> Dictionary:
	_ensure_campaign()
	if campaign == null:
		return _new_area(map_id)
	if not campaign.areas.has(map_id):
		campaign.areas[map_id] = _new_area(map_id)
	return campaign.areas[map_id]


func get_area_label(map_id: String) -> String:
	return str(get_area(map_id).get("label", map_id))


func get_all_areas() -> Dictionary:
	_ensure_campaign()
	return campaign.areas.duplicate(true) if campaign != null else {}


func reload_for_slot(slot: int = -1) -> void:
	if slot >= 0:
		GameState.active_save_slot = slot
	campaign = null
	_slot = -1
	_ensure_campaign()


func reset_campaign(slot: int = -1) -> void:
	var target := slot if slot >= 0 else (GameState.active_save_slot if GameState != null else 0)
	SaveSystem.delete_campaign(target)
	campaign = null
	_slot = -1
	_ensure_campaign()


func save_campaign_to_slot(slot: int) -> void:
	_ensure_campaign()
	if campaign != null:
		SaveSystem.save_campaign(campaign, slot)
		_slot = slot


# ==================== 回合推进 ====================

func wait_turns(count: int) -> Array[Dictionary]:
	_ensure_campaign()
	var reports: Array[Dictionary] = []
	if campaign == null:
		return reports
	for i in range(maxi(count, 1)):
		var lines := _advance_one_turn("wait", "", {})
		reports.append({"turn": campaign.turn, "lines": lines})
	# 理赔可能把物品放回仓库
	if GameState.profile != null:
		SaveSystem.save(GameState.profile, _slot)
	SaveSystem.save_campaign(campaign, _slot)
	return reports


func advance_after_raid(map_id: String, outcome: Dictionary) -> Dictionary:
	_ensure_campaign()
	var lines := _advance_one_turn("raid", map_id, outcome)
	SaveSystem.save_campaign(campaign, _slot)
	return {"turn": campaign.turn, "lines": lines}


func _advance_one_turn(source: String, raid_map_id: String, outcome: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if campaign == null:
		return lines
	campaign.turn += 1

	# 玩家不在时，所有区域都会自然变化
	var before: Dictionary = {}
	if source == "wait":
		for id in campaign.areas.keys():
			var area: Dictionary = campaign.areas[id]
			before[id] = {"supply": float(area.get("supply", 0.0)), "pressure": float(area.get("pressure", 0.0))}
	for id in campaign.areas.keys():
		_grow_area(campaign.areas[id])
	if source == "wait":
		for id in campaign.areas.keys():
			var area: Dictionary = campaign.areas[id]
			var old: Dictionary = before.get(id, {})
			var ds := float(area.get("supply", 0.0)) - float(old.get("supply", 0.0))
			var dp := float(area.get("pressure", 0.0)) - float(old.get("pressure", 0.0))
			if absf(ds) >= 0.5 or absf(dp) >= 0.5:
				lines.append("%s：补给 %+.0f，警戒 %+.0f" % [str(area.get("label", id)), ds, dp])
	if raid_map_id != "":
		lines.append_array(_apply_raid_outcome(raid_map_id, outcome))

	lines.append_array(_tick_effects(source == "wait"))
	lines.append_array(_process_claims())
	if not lines.is_empty():
		_push_log(campaign.turn, lines)
	return lines


func _grow_area(area: Dictionary) -> void:
	var supply := float(area.get("supply", 40.0))
	var pressure := float(area.get("pressure", 30.0))
	var supply_growth := float(area.get("supply_growth", 8.0))
	var pressure_growth := float(area.get("pressure_growth", 5.0))
	var cap := float(area.get("supply_cap", 100.0))
	var floor_pressure := float(area.get("pressure_floor", 0.0))

	var gain := supply_growth * (1.0 - pressure / 120.0) - maxf(pressure - 75.0, 0.0) * 0.25
	supply = clampf(supply + gain, 0.0, cap)
	var pressure_gain := pressure_growth * (0.5 + supply / 200.0)
	pressure = clampf(pressure + pressure_gain, floor_pressure, 100.0)
	area["supply"] = supply
	area["pressure"] = pressure


func _apply_raid_outcome(map_id: String, outcome: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var area := get_area(map_id)
	var success := bool(outcome.get("success", false))
	var kind := str(outcome.get("kind", "extract"))
	var kills := int(outcome.get("kills", 0))
	var value := int(outcome.get("value", 0))
	if success:
		area["supply"] = clampf(float(area.get("supply", 0.0)) - clampf(20.0 + value / 150.0, 20.0, 45.0), 0.0, float(area.get("supply_cap", 100.0)))
		area["pressure"] = clampf(float(area.get("pressure", 0.0)) - clampf(8.0 + kills * 2.0, 8.0, 35.0), float(area.get("pressure_floor", 0.0)), 100.0)
		lines.append("%s：补给 -%d，警戒 -%d" % [
			get_area_label(map_id), int(clampf(20.0 + value / 150.0, 20.0, 45.0)), int(clampf(8.0 + kills * 2.0, 8.0, 35.0)),
		])
	else:
		area["supply"] = clampf(float(area.get("supply", 0.0)) - 5.0, 0.0, float(area.get("supply_cap", 100.0)))
		var add := 12.0 if kind == "death" else 5.0
		area["pressure"] = clampf(float(area.get("pressure", 0.0)) + add, float(area.get("pressure_floor", 0.0)), 100.0)
		lines.append("%s：补给 -5，警戒 +%d" % [get_area_label(map_id), int(add)])
	area["last_raid_turn"] = campaign.turn
	return lines


func preview_wait(count: int) -> Array[Dictionary]:
	_ensure_campaign()
	var out: Array[Dictionary] = []
	if campaign == null:
		return out
	var simulated: Dictionary = campaign.areas.duplicate(true)
	for i in range(maxi(count, 1)):
		for id in simulated.keys():
			_grow_area(simulated[id])
	for id in simulated.keys():
		var before: Dictionary = get_area(id)
		var after: Dictionary = simulated[id]
		out.append({
			"map_id": id,
			"label": str(after.get("label", id)),
			"supply_before": float(before.get("supply", 0.0)),
			"supply_after": float(after.get("supply", 0.0)),
			"pressure_before": float(before.get("pressure", 0.0)),
			"pressure_after": float(after.get("pressure", 0.0)),
		})
	return out


func get_enemy_count_range(map: MapData) -> Vector2i:
	if map == null:
		return Vector2i(2, 4)
	var pressure := float(get_area(map.id).get("pressure", 30.0))
	var base := map.enemy_count_range
	var t := clampf(pressure / 100.0, 0.0, 1.0)
	var lo := roundi(lerpf(float(base.x), float(base.y), t))
	var hi := roundi(lerpf(float(base.x), float(base.y), t))
	return Vector2i(maxi(lo, 1), maxi(hi, lo))


func get_loot_modifiers(map_id: String) -> Dictionary:
	var supply := float(get_area(map_id).get("supply", 40.0))
	return {
		"count_mult": 0.55 + supply / 100.0 * 0.9,
		"valuable_mult": 0.5 + supply / 100.0,
	}


func get_current_loot_modifiers() -> Dictionary:
	if GameState.current_map == null:
		return {"count_mult": 1.0, "valuable_mult": 1.0}
	return get_loot_modifiers(GameState.current_map.id)


# ==================== 回合效果 ====================

func apply_effect(effect_id: String, turns: int = -1, source: String = "", magnitude: float = 1.0) -> bool:
	_ensure_campaign()
	var def: Dictionary = EFFECT_DEFS.get(effect_id, {})
	if def.is_empty() or campaign == null:
		return false
	var duration := turns if turns > 0 else int(def.get("duration", 1))
	var existing := _find_effect(effect_id)
	if not existing.is_empty() and str(def.get("stack_mode", "refresh")) == "refresh":
		existing["remaining"] = duration
		existing["total"] = duration
		existing["magnitude"] = magnitude
		existing["base_magnitude"] = magnitude
		existing["source"] = source
	else:
		campaign.player_effects.append({
			"effect_id": effect_id,
			"remaining": duration,
			"total": duration,
			"magnitude": magnitude,
			"base_magnitude": magnitude,
			"source": source,
		})
	SaveSystem.save_campaign(campaign, _slot)
	return true


func remove_effects_by_source(source: String) -> void:
	_ensure_campaign()
	if campaign == null or source == "":
		return
	for i in range(campaign.player_effects.size() - 1, -1, -1):
		if str(campaign.player_effects[i].get("source", "")) == source:
			campaign.player_effects.remove_at(i)
	SaveSystem.save_campaign(campaign, _slot)


func _find_effect(effect_id: String) -> Dictionary:
	if campaign == null:
		return {}
	for effect in campaign.player_effects:
		if str(effect.get("effect_id", "")) == effect_id:
			return effect
	return {}


func get_active_effects() -> Array[Dictionary]:
	_ensure_campaign()
	var out: Array[Dictionary] = []
	if campaign == null:
		return out
	for effect in campaign.player_effects:
		var def: Dictionary = EFFECT_DEFS.get(str(effect.get("effect_id", "")), {})
		if def.is_empty():
			continue
		var copy: Dictionary = effect.duplicate(true)
		copy["display_name"] = str(def.get("display_name", effect.get("effect_id", "")))
		copy["modifiers"] = def.get("modifiers", {}).duplicate(true)
		out.append(copy)
	return out


func get_effect_multiplier(key: String) -> float:
	var value := 1.0
	for effect in get_active_effects():
		var mods: Dictionary = effect.get("modifiers", {})
		if not mods.has(key):
			continue
		var base := float(mods[key])
		value *= lerpf(1.0, base, float(effect.get("magnitude", 1.0)))
	return value


func get_player_modifiers() -> Dictionary:
	var out := {
		"max_health_mult": get_effect_multiplier("max_health_mult"),
		"stamina_max_mult": get_effect_multiplier("stamina_max_mult"),
		"spread_mult": get_effect_multiplier("spread_mult"),
		"reload_time_mult": get_effect_multiplier("reload_time_mult"),
		"move_speed_mult": get_effect_multiplier("move_speed_mult"),
	}
	return out


func _tick_effects(allow_wait: bool) -> Array[String]:
	var lines: Array[String] = []
	if campaign == null:
		return lines
	for i in range(campaign.player_effects.size() - 1, -1, -1):
		var effect: Dictionary = campaign.player_effects[i]
		var def: Dictionary = EFFECT_DEFS.get(str(effect.get("effect_id", "")), {})
		if def.is_empty():
			campaign.player_effects.remove_at(i)
			continue
		if not bool(def.get("tick_on_wait", true)) and allow_wait:
			continue
		effect["remaining"] = int(effect.get("remaining", 1)) - 1
		if int(effect["remaining"]) <= 0:
			lines.append("%s已解除" % str(def.get("display_name", "效果")))
			campaign.player_effects.remove_at(i)
			continue
		effect["magnitude"] = _decayed_magnitude(def, effect)
	return lines


func _decayed_magnitude(def: Dictionary, effect: Dictionary) -> float:
	var total := maxi(int(effect.get("total", 1)), 1)
	var elapsed := maxi(total - int(effect.get("remaining", 0)), 0)
	var mode := str(def.get("decay_mode", "none"))
	match mode:
		"linear":
			return clampf(1.0 - float(elapsed) / float(total), 0.0, 1.0)
		"geometric":
			return clampf(pow(float(def.get("decay_factor", 0.5)), float(elapsed)), 0.0, 1.0)
		"steps":
			var steps: Array = def.get("decay_steps", [])
			if not steps.is_empty():
				return clampf(float(steps[mini(elapsed, steps.size() - 1)]), 0.0, 1.0)
	return 1.0


func get_effect_summary() -> String:
	var parts: PackedStringArray = []
	for effect in get_active_effects():
		parts.append("%s %d回合" % [str(effect.get("display_name", "")), int(effect.get("remaining", 0))])
	return " · ".join(parts)


# ==================== 保险 ====================

func get_insurable_items() -> Array[Dictionary]:
	_ensure_campaign()
	return InsuranceService.get_insurable_items(GameState.profile)


func quote_pending() -> int:
	_ensure_campaign()
	return InsuranceService.quote(get_insurable_items(), pending_insurance)


func begin_insurance_policy(profile: Profile) -> bool:
	_ensure_campaign()
	_policy.clear()
	if profile == null or pending_insurance.is_empty():
		return true
	var all_items := InsuranceService.get_insurable_items(profile)
	var selected: Array[Dictionary] = []
	var sources: Array[String] = []
	for source in pending_insurance:
		var entry := InsuranceService.find_entry(all_items, source)
		if entry.is_empty():
			continue
		selected.append(entry)
		sources.append(source)
	var total := InsuranceService.quote(all_items, sources)
	if total <= 0:
		pending_insurance.clear()
		return true
	if int(profile.currency) < total:
		return false
	profile.currency = int(profile.currency) - total
	var items: Array[Dictionary] = []
	for entry in selected:
		items.append({
			"source": str(entry.get("source", "")),
			"stack": GameState._copy_stack(entry.get("stack")),
			"premium": int(entry.get("premium", 0)),
			"display_name": str(entry.get("display_name", "")),
		})
	_policy = {
		"items": items,
		"paid_total": total,
		"slot": _slot,
	}
	pending_insurance.clear()
	return true


func cancel_insurance_policy(refund: bool = false) -> void:
	if refund and not _policy.is_empty() and GameState.profile != null:
		GameState.profile.currency = int(GameState.profile.currency) + int(_policy.get("paid_total", 0))
	_policy.clear()


func end_insurance_policy() -> void:
	_policy.clear()


func get_policy_items() -> Array:
	return _policy.get("items", []).duplicate(true)


func handle_player_death(profile: Profile, map_id: String) -> Array[String]:
	_ensure_campaign()
	var lines: Array[String] = []
	if profile == null:
		_policy.clear()
		return lines
	var dropped := _take_dropped_items(profile)
	var policy_sources := {}
	for item in _policy.get("items", []):
		policy_sources[str(item.get("source", ""))] = item
	for entry in dropped:
		var source := str(entry.get("source", ""))
		var stack: ItemStack = entry.get("stack")
		if policy_sources.has(source):
			var claim := _create_claim(stack, source, map_id)
			campaign.insurance_claims.append(claim)
			lines.append("理赔登记（必回）：%s，预计第 %d 回合回仓库" % [stack.item.display_name, int(claim["return_turn"])])
		else:
			lines.append("永久丢失：%s" % stack.item.display_name)
	_policy.clear()
	SaveSystem.save_campaign(campaign, _slot)
	return lines


func _take_dropped_items(profile: Profile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mode := int(profile.death_drop_mode)
	if mode == 2:
		return out

	if mode == 0:
		for i in range(profile.equipped_weapons.size()):
			var stack: ItemStack = profile.equipped_weapons[i]
			if stack == null or stack.item == null:
				continue
			out.append({"source": "weapon:%d" % i, "stack": GameState._copy_stack(stack)})
			profile.equipped_weapons[i] = null
		if typeof(profile.equipment) == TYPE_DICTIONARY:
			for slot_id in profile.equipment.keys():
				var stack = profile.equipment[slot_id]
				if stack == null or not (stack is ItemStack) or stack.item == null:
					continue
				out.append({"source": "equipment:%s" % str(slot_id), "stack": GameState._copy_stack(stack)})
			profile.equipment.clear()

	# 背包内容在 ALL / EQUIPMENT_KEPT 下都会掉
	for i in range(profile.backpack.size()):
		var stack: ItemStack = profile.backpack[i]
		if stack == null or stack.item == null:
			continue
		out.append({"source": "backpack:%d" % i, "stack": GameState._copy_stack(stack)})
	profile.backpack.clear()
	return out


func _create_claim(stack: ItemStack, source: String, map_id: String) -> Dictionary:
	var pressure := float(get_area(map_id).get("pressure", 30.0))
	var extra := 1 if pressure > 70.0 else 0
	var delay := INSURANCE_BASE_TURNS + extra
	return {
		"id": campaign.insurance_claims.size() + 1,
		"source": source,
		"area_id": map_id,
		"item_name": stack.item.display_name,
		"stack_data": SaveSystem.serialize_stack(stack),
		"lost_turn": campaign.turn,
		"return_turn": campaign.turn + delay,
		"resolved": false,
	}


func _process_claims() -> Array[String]:
	var lines: Array[String] = []
	if campaign == null:
		return lines
	for claim in campaign.insurance_claims:
		if bool(claim.get("resolved", false)):
			continue
		if int(claim.get("return_turn", 9999)) > campaign.turn:
			continue
		claim["resolved"] = true
		# 保险是必回：不做概率判定；旧存档里带 success=false 的理赔也按必回处理。
		var stack := SaveSystem.deserialize_stack(claim.get("stack_data", {}))
		if stack != null and GameState.profile != null:
			GameState.profile.stash.append(stack)
			lines.append("保险回收：%s" % str(claim.get("item_name", "物品")))
		else:
			lines.append("保险回收失败：物品数据损坏")
	# 只保留最近 40 条理赔
	if campaign.insurance_claims.size() > 40:
		var keep: Array[Dictionary] = []
		for i in range(campaign.insurance_claims.size() - 40, campaign.insurance_claims.size()):
			keep.append(campaign.insurance_claims[i])
		campaign.insurance_claims = keep
	return lines


func get_pending_claims() -> Array[Dictionary]:
	_ensure_campaign()
	var out: Array[Dictionary] = []
	if campaign == null:
		return out
	for claim in campaign.insurance_claims:
		if not bool(claim.get("resolved", false)):
			out.append(claim.duplicate(true))
	return out


# ==================== 日志 ====================

func _push_log(turn: int, lines: Array[String]) -> void:
	if campaign == null:
		return
	campaign.log.append({"turn": turn, "lines": lines})
	while campaign.log.size() > 40:
		campaign.log.pop_front()


func get_last_reports(count: int = 3) -> Array[Dictionary]:
	_ensure_campaign()
	var out: Array[Dictionary] = []
	if campaign == null:
		return out
	var start := maxi(campaign.log.size() - count, 0)
	for i in range(start, campaign.log.size()):
		out.append(campaign.log[i].duplicate(true))
	return out
