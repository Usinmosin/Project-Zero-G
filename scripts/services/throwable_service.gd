class_name ThrowableService

# 投掷物使用与爆炸结算。数据在 ThrowableData，新增手榴弹只加 .tres。

const THROWN_SCENE := preload("res://scenes/items/thrown_grenade.tscn")
const EXPLOSION_SCENE := preload("res://scenes/effects/explosion.tscn")

const WORLD_MASK := 4
const TARGET_MASK := 7 # World(4) + Enemy(2) + Player(1)


static func throw_from(player: Node, stack: ItemStack) -> String:
	if player == null or stack == null or not (stack.item is ThrowableData):
		return ""
	var data := stack.item as ThrowableData
	var player_3d := player as Node3D
	if player_3d == null:
		return ""
	var camera := player.get_node_or_null("Head/Camera3D") as Camera3D
	if camera == null:
		return ""
	var scene := player.get_tree().current_scene
	if scene == null:
		return ""
	if player.inventory == null or player.inventory.items.find(stack) < 0:
		return ""
	var now := Time.get_ticks_msec() / 1000.0
	var last := float(player.get_meta("last_throw_time", -999.0))
	if now - last < data.throw_cooldown:
		return "投掷冷却中…"
	player.set_meta("last_throw_time", now)

	var forward := -camera.global_transform.basis.z
	var velocity := (forward + Vector3.UP * data.throw_upward).normalized() * data.throw_speed
	var thrown := THROWN_SCENE.instantiate() as ThrownGrenade
	scene.add_child(thrown)
	thrown.global_position = camera.global_position + forward * 0.55 - Vector3.UP * 0.12
	thrown.setup(data, velocity, player_3d)

	if data.pin_sound != null:
		var pin := AudioStreamPlayer3D.new()
		pin.stream = data.pin_sound
		pin.bus = &"SFX"
		pin.unit_size = 4.0
		pin.max_distance = 15.0
		pin.volume_db = -2.0
		scene.add_child(pin)
		pin.global_position = player_3d.global_position + Vector3.UP * 1.2
		pin.finished.connect(pin.queue_free)
		pin.play()

	stack.count -= 1
	if stack.count <= 0:
		player.inventory.items.erase(stack)
	player.inventory.inventory_changed.emit()
	EventBus.item_used.emit(data.id)
	return "投出 %s" % data.display_name


static func detonate(data: ThrowableData, center: Vector3, thrower: Node3D, grenade_rid: RID) -> void:
	if data == null:
		return
	_spawn_explosion(data, center)
	if data.is_fragmentation():
		_apply_fragments(data, center, grenade_rid)
		_apply_blast(data, center, thrower, grenade_rid)
	elif data.is_emp():
		_apply_blast(data, center, thrower, grenade_rid)
	else:
		_apply_blast(data, center, thrower, grenade_rid)


static func _apply_fragments(data: ThrowableData, center: Vector3, grenade_rid: RID) -> void:
	if data.fragment_count <= 0 or data.fragment_damage <= 0.0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var space := _space(tree)
	if space == null:
		return
	var profile := _damage_profile(data)
	var origin := center + Vector3.UP * 0.2
	var exclude: Array[RID] = [grenade_rid]
	for i in data.fragment_count:
		var dir := _random_direction()
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * data.fragment_range, TARGET_MASK)
		query.exclude = exclude
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var collider := hit["collider"] as Object
		if collider == null:
			continue
		if collider is Node and (collider as Node).is_in_group("player") and not data.affects_player:
			continue
		if collider.has_method("take_damage_typed"):
			collider.take_damage_typed(data.fragment_damage, profile, hit["position"], dir)
		elif collider.has_method("take_damage"):
			collider.take_damage(data.fragment_damage, hit["position"], dir)


static func _apply_blast(data: ThrowableData, center: Vector3, thrower: Node3D, grenade_rid: RID) -> void:
	if data.explosion_damage <= 0.0 or data.explosion_radius <= 0.0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var space := _space(tree)
	if space == null:
		return
	var profile := _damage_profile(data)
	var origin := center + Vector3.UP * 0.25
	var exclude: Array[RID] = [grenade_rid]

	for node in tree.get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead():
			continue
		var target := enemy.global_position + Vector3.UP * 1.0
		var distance := origin.distance_to(target)
		if distance > data.explosion_radius:
			continue
		if not _has_line_of_sight(space, origin, target, exclude):
			continue
		var t := clampf(1.0 - distance / maxf(data.explosion_radius, 0.001), 0.0, 1.0)
		var damage := lerpf(data.explosion_min_damage, data.explosion_damage, t)
		var dir := (target - origin).normalized()
		enemy.take_damage_part_typed(damage, "thorax", profile, target, dir)
		if data.is_emp() and enemy.enemy_data != null and enemy.enemy_data.is_mechanical():
			enemy.apply_emp_stun(data.emp_stun_duration)

	var player := tree.get_first_node_in_group("player") as Node3D
	if player != null and data.affects_player:
		var target := player.global_position + Vector3.UP * 1.0
		var distance := origin.distance_to(target)
		if distance <= data.explosion_radius and _has_line_of_sight(space, origin, target, exclude):
			var t := clampf(1.0 - distance / maxf(data.explosion_radius, 0.001), 0.0, 1.0)
			var damage := lerpf(data.explosion_min_damage, data.explosion_damage, t)
			if player.has_method("take_damage_typed"):
				player.take_damage_typed(damage, profile, target, (target - origin).normalized())


static func _damage_profile(data: ThrowableData) -> Dictionary:
	var effects := {}
	if data.bleed_chance > 0.0:
		effects["bleed"] = {
			"chance": data.bleed_chance,
			"damage": data.bleed_damage,
			"duration": data.bleed_duration,
		}
	if data.emp_damage > 0.0:
		effects["emp"] = {
			"chance": 1.0,
			"damage": data.emp_damage,
			"duration": data.emp_duration,
		}
	return {
		"biological": data.damage_vs_biological,
		"mechanical": data.damage_vs_mechanical,
		"armor": data.damage_vs_armor,
		"effects": effects,
	}


static func _has_line_of_sight(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	query.exclude = exclude
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	return hit.is_empty()


static func _random_direction() -> Vector3:
	var z := randf_range(-1.0, 1.0)
	var a := randf_range(0.0, TAU)
	var r := sqrt(maxf(1.0 - z * z, 0.0))
	return Vector3(cos(a) * r, z, sin(a) * r).normalized()


static func _space(tree: SceneTree) -> PhysicsDirectSpaceState3D:
	var scene := tree.current_scene as Node3D
	if scene == null:
		return null
	var world := scene.get_world_3d()
	return world.direct_space_state if world != null else null


static func _spawn_explosion(data: ThrowableData, center: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var effect := EXPLOSION_SCENE.instantiate()
	tree.current_scene.add_child(effect)
	effect.global_position = center
	if effect.has_method("setup"):
		effect.setup(data.explosion_color, data.explosion_scale)

	if data.explosion_sound == null:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = data.explosion_sound
	audio.bus = &"SFX"
	audio.unit_size = 14.0
	audio.max_distance = 100.0
	audio.volume_db = data.explosion_volume_db
	audio.add_to_group("explosion_sfx")
	tree.current_scene.add_child(audio)
	audio.global_position = center
	audio.finished.connect(audio.queue_free)
	audio.play()
