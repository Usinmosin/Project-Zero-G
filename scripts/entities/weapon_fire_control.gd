class_name WeaponFireControl
extends Node

# 开火/近战/弹丸/后坐力/经验的执行层。
# 依赖 WeaponContext（当前武器、相机、视图、后坐）和 WeaponFeedback（音效/视图动作）。
# 控制器保留 _try_fire / _melee_attack 包装供输入和测试调用。

var _c = null
var _ctx: WeaponContext = null
var _fb: WeaponFeedback = null


func setup(controller, context: WeaponContext = null, feedback: WeaponFeedback = null) -> void:
	_c = controller
	_ctx = context
	_fb = feedback


func _skill_mods() -> Dictionary:
	if _ctx == null or _ctx.data == null:
		return {}
	var result := SkillEffectService.weapon_modifiers(_ctx.data, _ctx.state, _ctx.owner_body)
	return result.get("totals", {})


func try_fire() -> void:
	if _c == null or _ctx == null or _ctx.data == null or _ctx.state == null:
		return
	if _c._fire_cooldown > 0.0:
		return
	if _ctx.data.is_melee():
		melee_attack()
		return
	if _ctx.state.magazine_ammo <= 0:
		_c._try_reload()
		return

	_c._fire_cooldown = AttachmentService.get_effective_fire_rate(_ctx.data, _ctx.state)
	var shots := 1
	if WeaponFireModeService.effective(_ctx.data, _ctx.state) == WeaponData.FireMode.DOUBLE and _ctx.state.magazine_ammo >= 2:
		shots = 2
	_ctx.state.magazine_ammo -= shots
	var skill_mods := _skill_mods()
	var durability_mult := float(skill_mods.get("durability", 1.0))
	# 枪管与枪机分开磨损：装了部件就磨损部件，否则磨损原装
	_wear_part_or_builtin("barrel", maxf(_ctx.data.durability_loss_per_shot, 0.0) * shots * durability_mult)
	if _ctx.data.action_durability_enabled():
		_wear_part_or_builtin("action", maxf(_ctx.data.action_loss_per_shot, 0.0) * shots * durability_mult)
	_c.ammo_changed.emit(_ctx.state.magazine_ammo, _ctx.capacity())

	if _fb != null:
		_fb.on_shot(_ctx.data, shots)
	EventBus.skill_exp_gained.emit("shooting", 0.5)
	award_weapon_tag_exp()

	for i in range(shots):
		spawn_projectile()

	apply_recoil()

	var owner_node := _ctx.owner_body
	if owner_node != null:
		EventBus.noise_emitted.emit(owner_node.global_position, 35.0, "gunshot")


# 装了对应部件就磨损部件，否则磨损武器原装那段
func _wear_part_or_builtin(slot_id: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var part := AttachmentService.get_part_in_slot(_ctx.state, slot_id)
	if part != null:
		var current := float(_ctx.state.part_durability.get(slot_id, part.part_max_durability))
		_ctx.state.part_durability[slot_id] = maxf(current - amount * maxf(part.part_wear_mult, 0.0), 0.0)
		return
	if slot_id == "action":
		_ctx.state.action_durability = maxf(_ctx.state.action_current(_ctx.data) - amount, 0.0)
	else:
		_ctx.state.current_durability = maxf(_ctx.state.current_durability - amount, 0.0)

func melee_attack() -> void:
	if _c == null or _ctx == null or _ctx.data == null or not _ctx.data.is_melee():
		return
	if _ctx.data.shoot_sound != null and _ctx.shoot_player != null:
		_ctx.shoot_player.stream = _ctx.data.shoot_sound
		_ctx.shoot_player.play()
	var mods := _skill_mods()
	var player := _ctx.owner_body
	var melee_speed := float(mods.get("melee_speed", 1.0))
	_c._fire_cooldown = maxf(_ctx.data.fire_rate / maxf(melee_speed, 0.05), 0.1)
	award_weapon_tag_exp()

	var damage: float = _ctx.data.melee_damage * float(mods.get("melee_damage", 1.0)) * _bionic_mult("melee")

	var origin: Vector3 = _ctx.camera.global_position if _ctx.camera != null else player.global_position + Vector3.UP * 1.5
	var forward: Vector3 = -_ctx.camera.global_transform.basis.z if _ctx.camera != null else -player.global_transform.basis.z
	forward = forward.normalized()
	var half_arc := deg_to_rad(_ctx.data.melee_arc_deg * 0.5)
	var world_3d: World3D = null
	if _ctx.camera != null:
		world_3d = _ctx.camera.get_world_3d()
	elif _ctx.owner_body != null:
		world_3d = _ctx.owner_body.get_world_3d()
	if world_3d == null:
		return
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy == null or not is_instance_valid(enemy) or enemy.is_dead():
			continue
		var target: Vector3 = enemy.global_position + Vector3.UP * 1.0
		var to := target - origin
		if to.length() > _ctx.data.melee_range:
			continue
		if forward.dot(to.normalized()) < cos(half_arc):
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, target, 4)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			continue
		enemy.take_damage(damage, target, forward)

	if _fb != null:
		_fb.on_melee(_ctx.data)
	if player != null and player.has_method("consume_stamina"):
		var stamina_cost := maxf(_ctx.data.melee_stamina_cost, 0.0) * float(mods.get("melee_stamina", 1.0))
		player.consume_stamina(stamina_cost)
	var noise_origin: Vector3 = origin
	if player != null:
		noise_origin = player.global_position
	EventBus.noise_emitted.emit(noise_origin, 8.0, "melee")


func _bionic_mult(kind: String) -> float:
	if _ctx == null or _ctx.owner_body == null:
		return 1.0
	if _ctx.owner_body.has_method("bionic_modifier"):
		return float(_ctx.owner_body.bionic_modifier(kind))
	return 1.0

func apply_recoil() -> void:
	if _c == null or _ctx == null or _ctx.data == null:
		return
	var limb: Dictionary = _ctx.limb_penalties()
	var mods := _skill_mods()
	var recoil_mult := float(mods.get("recoil", 1.0)) * _bionic_mult("recoil")
	if _ctx.recoil != null and _ctx.recoil.has_method("apply_recoil_stats"):
		var r := AttachmentService.get_effective_recoil(_ctx.data, _ctx.state)
		var ergo := AttachmentService.get_effective_ergonomics(_ctx.data, _ctx.state)
		_ctx.recoil.apply_recoil_stats(
			r.pitch * float(limb["recoil"]) * recoil_mult,
			r.yaw * float(limb["recoil"]) * recoil_mult,
			_ctx.data.recoil_max_pitch,
			r.recovery,
			ergo
		)
	if _ctx.weapon_view != null and _ctx.weapon_view.has_method("kick_recoil"):
		_ctx.weapon_view.kick_recoil(_ctx.data.recoil_view_kick * float(limb["recoil"]) * recoil_mult)


func award_weapon_tag_exp() -> void:
	if _ctx == null or _ctx.data == null or _ctx.owner_body == null:
		return
	var skill_system = _ctx.owner_body.get_node_or_null("SkillSystem")
	if skill_system == null or not skill_system.has_method("add_weapon_tag_exp"):
		return
	for tag in AttachmentService.get_effective_tags(_ctx.data, _ctx.state):
		skill_system.add_weapon_tag_exp(
			tag,
			_ctx.data.skill_exp_per_shot,
			AttachmentService.get_tag_exp_multiplier(_ctx.data, _ctx.state, tag)
		)


func spawn_projectile() -> void:
	if _ctx == null or _ctx.data == null or _ctx.data.projectile_scene == null:
		return
	if not is_instance_valid(_ctx.projectiles):
		_ctx.projectiles = get_tree().get_first_node_in_group("projectiles")
		if _ctx.projectiles == null:
			return

	var base_dir: Vector3 = -_ctx.camera.global_transform.basis.z
	var shooter_velocity := Vector3.ZERO
	if _ctx.owner_body is CharacterBody3D and _c.inherit_player_velocity > 0.0:
		shooter_velocity = (_ctx.owner_body as CharacterBody3D).velocity * _c.inherit_player_velocity
		shooter_velocity.y = 0.0

	var stats: Dictionary = GunfireService.resolve_ammo(_ctx.state.loaded_ammo_id)
	var spread_mult: float = float(_ctx.limb_penalties()["spread"]) * _ctx.encumbrance_spread_multiplier()
	spread_mult *= float(_skill_mods().get("spread", 1.0))
	if _ctx.aiming:
		spread_mult *= clampf(_ctx.data.aim_spread_multiplier, 0.0, 2.0)
	var durability_spread: float = AttachmentService.barrel_spread_multiplier(_ctx.data, _ctx.state) * WeaponTierService.spread_mult(_ctx.state.tier) * _bionic_mult("spread")
	var base_spread: float = AttachmentService.get_effective_spread(_ctx.data, _ctx.state)
	var pellets: int = maxi(int(stats.get("pellets", 1)), 1)
	for i in range(pellets):
		var dir: Vector3 = GunfireService.apply_spread(base_dir, base_spread * spread_mult * durability_spread)
		GunfireService.spawn_projectile(
			_ctx.projectiles,
			_ctx.data.projectile_scene,
			_ctx.camera.global_position,
			dir,
			stats,
			shooter_velocity,
			false,
			0,
			_ctx.data.projectile_visual,
		)
