class_name WeaponFireControl
extends Node

# 开火/近战/弹丸/后坐力/抛壳/经验的执行层。
# 由 WeaponController 持有；控制器保留 _try_fire / _melee_attack 包装供输入和测试调用。

var _c = null


func setup(controller, _context = null) -> void:
	_c = controller


func try_fire() -> void:
	if _c == null or _c._fire_cooldown > 0.0:
		return
	if _c._current_data == null:
		return
	if _c._current_data.is_melee():
		melee_attack()
		return
	if _c._current_state.magazine_ammo <= 0:
		_c._try_reload()
		return

	_c._fire_cooldown = AttachmentService.get_effective_fire_rate(_c._current_data, _c._current_state)
	var shots := 1
	if _c.get_effective_fire_mode() == WeaponData.FireMode.DOUBLE and _c._current_state.magazine_ammo >= 2:
		shots = 2
	_c._current_state.magazine_ammo -= shots
	_c._current_state.current_durability = maxf(
		_c._current_state.current_durability - maxf(_c._current_data.durability_loss_per_shot, 0.0) * shots, 0.0
	)
	_c.ammo_changed.emit(_c._current_state.magazine_ammo, AttachmentService.get_effective_mag_capacity(_c._current_data, _c._current_state))

	if _c._current_data.shoot_sound != null and _c._shoot_player != null:
		_c._shoot_player.stream = _c._current_data.shoot_sound
		_c._shoot_player.play()
	EventBus.skill_exp_gained.emit("shooting", 0.5)
	award_weapon_tag_exp()
	for i in range(shots):
		schedule_shell_drop()
	schedule_bolt_action()

	if _c._weapon_view != null:
		_c._weapon_view.play_fire()

	for i in range(shots):
		spawn_projectile()

	apply_recoil()

	var owner_node: Node3D = _c.get_parent() as Node3D
	if owner_node != null:
		EventBus.noise_emitted.emit(owner_node.global_position, 35.0, "gunshot")


func melee_attack() -> void:
	if _c == null or _c._current_data == null or not _c._current_data.is_melee():
		return
	_c._fire_cooldown = maxf(_c._current_data.fire_rate, 0.1)
	award_weapon_tag_exp()

	var level := 1
	var player: Node = _c.get_parent()
	var skill_system = player.get_node_or_null("SkillSystem")
	if skill_system != null and skill_system.has_method("get_skill_level"):
		level = int(skill_system.get_skill_level("melee"))
	var damage: float = _c._current_data.melee_damage * (1.0 + 0.10 * maxi(level - 1, 0))

	var origin: Vector3 = _c._camera.global_position if _c._camera != null else player.global_position + Vector3.UP * 1.5
	var forward: Vector3 = -_c._camera.global_transform.basis.z if _c._camera != null else -player.global_transform.basis.z
	forward = forward.normalized()
	var half_arc := deg_to_rad(_c._current_data.melee_arc_deg * 0.5)
	var space: PhysicsDirectSpaceState3D = _c.get_world_3d().direct_space_state

	for enemy in _c.get_tree().get_nodes_in_group("enemy"):
		if enemy == null or not is_instance_valid(enemy) or enemy.is_dead():
			continue
		var target: Vector3 = enemy.global_position + Vector3.UP * 1.0
		var to := target - origin
		if to.length() > _c._current_data.melee_range:
			continue
		if forward.dot(to.normalized()) < cos(half_arc):
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, target, 4)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			continue
		enemy.take_damage(damage, target, forward)

	if _c._weapon_view != null:
		_c._weapon_view.kick_recoil(3.0)
		if _c._current_data.sprite_frames != null:
			_c._weapon_view.play_fire()
	var noise_origin: Vector3 = origin
	var player_3d := player as Node3D
	if player_3d != null:
		noise_origin = player_3d.global_position
	EventBus.noise_emitted.emit(noise_origin, 8.0, "melee")


func apply_recoil() -> void:
	if _c == null or _c._current_data == null:
		return
	var limb: Dictionary = _c._limb_penalties()
	if _c._recoil != null and _c._recoil.has_method("apply_recoil_stats"):
		var r := AttachmentService.get_effective_recoil(_c._current_data, _c._current_state)
		var ergo := AttachmentService.get_effective_ergonomics(_c._current_data, _c._current_state)
		_c._recoil.apply_recoil_stats(
			r.pitch * float(limb["recoil"]),
			r.yaw * float(limb["recoil"]),
			_c._current_data.recoil_max_pitch,
			r.recovery,
			ergo
		)
	if _c._weapon_view != null and _c._weapon_view.has_method("kick_recoil"):
		_c._weapon_view.kick_recoil(_c._current_data.recoil_view_kick * float(limb["recoil"]))


func schedule_shell_drop() -> void:
	if _c == null or _c._shell_drop_player == null or _c._shell_drop_player.stream == null:
		return
	var delay: float = _c.shell_drop_delay + randf_range(-_c.shell_drop_delay_variance, _c.shell_drop_delay_variance)
	_c.get_tree().create_timer(delay).timeout.connect(
		func():
			if is_instance_valid(_c._shell_drop_player):
				_c._shell_drop_player.play()
	)


func award_weapon_tag_exp() -> void:
	if _c == null or _c._current_data == null:
		return
	var player: Node = _c.get_parent()
	if player == null:
		return
	var skill_system = player.get_node_or_null("SkillSystem")
	if skill_system == null or not skill_system.has_method("add_weapon_tag_exp"):
		return
	for tag in AttachmentService.get_effective_tags(_c._current_data, _c._current_state):
		skill_system.add_weapon_tag_exp(
			tag,
			_c._current_data.skill_exp_per_shot,
			AttachmentService.get_tag_exp_multiplier(_c._current_data, _c._current_state, tag)
		)


func schedule_bolt_action() -> void:
	if _c == null or _c._current_data == null or not _c._current_data.bolt_action or _c._current_data.bolt_sound == null:
		return
	var sound: AudioStream = _c._current_data.bolt_sound
	_c.get_tree().create_timer(0.28).timeout.connect(
		func():
			if is_instance_valid(_c._bolt_player) and sound != null:
				_c._bolt_player.stream = sound
				_c._bolt_player.play()
	)


func spawn_projectile() -> void:
	if _c == null or _c._current_data == null or _c._current_data.projectile_scene == null:
		return
	if not is_instance_valid(_c._projectiles):
		_c._projectiles = _c.get_tree().get_first_node_in_group("projectiles")
		if _c._projectiles == null:
			return

	var base_dir: Vector3 = -_c._camera.global_transform.basis.z
	var shooter_velocity := Vector3.ZERO
	var body: Node = _c.get_parent()
	if body is CharacterBody3D and _c.inherit_player_velocity > 0.0:
		shooter_velocity = (body as CharacterBody3D).velocity * _c.inherit_player_velocity
		shooter_velocity.y = 0.0

	var stats: Dictionary = GunfireService.resolve_ammo(_c._current_state.loaded_ammo_id)
	var spread_mult: float = float(_c._limb_penalties()["spread"]) * _c._encumbrance_spread_multiplier()
	if _c._aiming:
		spread_mult *= clampf(_c._current_data.aim_spread_multiplier, 0.0, 2.0)
	var durability_spread := 1.0
	if _c._current_state != null:
		durability_spread = _c._current_data.get_durability_spread_multiplier(_c._current_state.current_durability)
	var base_spread: float = _c.get_current_spread_angle()
	var pellets: int = maxi(int(stats.get("pellets", 1)), 1)
	for i in range(pellets):
		var dir: Vector3 = GunfireService.apply_spread(base_dir, base_spread * spread_mult * durability_spread)
		GunfireService.spawn_projectile(
			_c._projectiles,
			_c._current_data.projectile_scene,
			_c._camera.global_position,
			dir,
			stats,
			shooter_velocity,
			false,
			0,
			_c._current_data.projectile_visual,
		)
