extends Node3D

# 投掷物/爆炸物验证：资源加载、破片、流血、高爆、EMP 瘫痪。


func _ready() -> void:
	var t67 := load("res://data/items/throwables/type67_grenade.tres") as ThrowableData
	var he := load("res://data/items/throwables/he_grenade.tres") as ThrowableData
	var emp := load("res://data/items/throwables/emp_grenade.tres") as ThrowableData
	print("[throw] t67=", t67 != null, " he=", he != null, " emp=", emp != null)
	if t67 == null or he == null or emp == null:
		get_tree().quit(1)
		return
	print("[throw] t67 type=", t67.item_type, " frags=", t67.fragment_count, " dmg=", t67.fragment_damage,
		" bleed=", t67.bleed_chance)
	print("[throw] he dmg=", he.explosion_damage, " radius=", he.explosion_radius)
	print("[throw] emp mech=", emp.damage_vs_mechanical, " stun=", emp.emp_stun_duration)

	var melee := _spawn_enemy("res://data/enemies/melee_scav.tres", Vector3(0, 0, 0))
	var drone := _spawn_enemy("res://data/enemies/drone_scav.tres", Vector3(30, 1.5, 0))
	var frag_target := _spawn_enemy("res://data/enemies/quadruped_scav.tres", Vector3(60, 0, 0))
	await get_tree().physics_frame

	var before_he := _hp(melee)
	ThrowableService.detonate(he, melee.global_position + Vector3.UP, null, RID())
	await get_tree().physics_frame
	print("[throw] HE health ", before_he, " -> ", _hp(melee), " dead=", melee.is_dead())

	var before_emp := _hp(drone)
	ThrowableService.detonate(emp, drone.global_position, null, RID())
	await get_tree().physics_frame
	print("[throw] EMP health ", before_emp, " -> ", _hp(drone),
		" stunned=", drone.is_emp_stunned())

	var before_frag := _hp(frag_target)
	ThrowableService.detonate(t67, frag_target.global_position + Vector3.UP * 1.0, null, RID())
	await get_tree().physics_frame
	print("[throw] FRAG health ", before_frag, " -> ", _hp(frag_target),
		" bleed=", (frag_target.get_node("DamageController") as DamageController).has_effect("bleed"))
	# 真实投掷：玩家相机 + 背包 → 消耗 1 个、生成 ThrownGrenade
	var player := (load("res://scenes/entities/player.tscn") as PackedScene).instantiate()
	add_child(player)
	player.global_position = Vector3(0, 0, 20)
	await get_tree().process_frame
	var stack := ItemStack.new()
	stack.item = t67
	stack.count = 2
	player.inventory.items.append(stack)
	var msg := ThrowableService.throw_from(player, stack)
	await get_tree().process_frame
	print("[throw] use='", msg, "' left=", stack.count, " grenades=", get_tree().get_nodes_in_group("thrown_grenade").size())

	await get_tree().create_timer(1.6).timeout
	get_tree().quit(0)


func _spawn_enemy(data_path: String, position: Vector3) -> Enemy:
	var enemy := (load("res://scenes/entities/enemy.tscn") as PackedScene).instantiate() as Enemy
	enemy.enemy_data = load(data_path)
	add_child(enemy)
	enemy.global_position = position
	return enemy


func _hp(enemy: Enemy) -> float:
	var health := enemy.get_node("HealthComponent") as HealthComponent
	return health.current_health if health != null else -1.0
