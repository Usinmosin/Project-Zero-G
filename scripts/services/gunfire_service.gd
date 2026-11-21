class_name GunfireService

# 玩家与敌人共用的枪械核心：解析弹药数据、计算散布、生成子弹。
# 不持有状态，纯静态函数；音效/后坐/经验等表现仍留在各自调用方。

# 从装填的子弹 id 解析伤害/弹速/重力/呼啸音；找不到给默认值
static func resolve_ammo(loaded_ammo_id: String) -> Dictionary:
	var ammo := ContentRegistry.get_item(loaded_ammo_id) as AmmoData
	if ammo != null:
		return {
			"damage": ammo.damage,
			"speed": ammo.projectile_speed,
			"gravity": ammo.gravity,
			"pellets": maxi(ammo.pellets_per_shot, 1),
			"whiz": ammo.whiz_sound,
			"impact": ammo.impact_sound,
			"impact_flesh": ammo.impact_flesh_sound,
			"damage_vs_biological": ammo.damage_vs_biological,
			"damage_vs_mechanical": ammo.damage_vs_mechanical,
			"damage_vs_armor": ammo.damage_vs_armor,
			"effects": {
				"bleed": {"chance": ammo.bleed_chance, "damage": ammo.bleed_damage, "duration": ammo.bleed_duration},
				"burn": {"chance": ammo.burn_chance, "damage": ammo.burn_damage, "duration": ammo.burn_duration},
				"poison": {"chance": ammo.poison_chance, "damage": ammo.poison_damage, "duration": ammo.poison_duration},
				"emp": {"chance": ammo.emp_chance, "damage": ammo.emp_damage, "duration": ammo.emp_duration},
			},
		}
	return {"damage": 10.0, "speed": 60.0, "gravity": 9.8, "pellets": 1, "whiz": null,
		"impact": null, "impact_flesh": null,
		"damage_vs_biological": 1.0, "damage_vs_mechanical": 1.0, "damage_vs_armor": 1.0,
		"effects": {}}


# 给基准方向加随机散布（角度制）；0 表示绝对精准
static func apply_spread(base_dir: Vector3, spread_deg: float) -> Vector3:
	if spread_deg <= 0.0:
		return base_dir
	var r := deg_to_rad(spread_deg)
	var dir := base_dir
	dir = dir.rotated(Vector3.RIGHT, randf_range(-1.0, 1.0) * r)
	dir = dir.rotated(Vector3.UP, randf_range(-1.0, 1.0) * r)
	return dir.normalized()


# 生成一颗子弹并注入飞行参数；collision_mask 为 0 时沿用场景默认
static func spawn_projectile(
	container: Node,
	scene: PackedScene,
	origin: Vector3,
	dir: Vector3,
	stats: Dictionary,
	extra_velocity: Vector3 = Vector3.ZERO,
	whiz_for_player: bool = false,
	collision_mask: int = 0,
	visual: ProjectileVisualData = null,
) -> Projectile:
	if container == null or scene == null:
		return null
	var bullet := scene.instantiate() as Projectile
	container.add_child(bullet)
	bullet.global_position = origin
	if collision_mask != 0:
		bullet.collision_mask = collision_mask
	bullet.setup(
		dir,
		float(stats.get("damage", 10.0)),
		float(stats.get("speed", 60.0)),
		float(stats.get("gravity", 9.8)),
		extra_velocity,
		stats.get("whiz") as AudioStream,
		whiz_for_player,
		{
			"biological": float(stats.get("damage_vs_biological", 1.0)),
			"mechanical": float(stats.get("damage_vs_mechanical", 1.0)),
			"armor": float(stats.get("damage_vs_armor", 1.0)),
			"effects": stats.get("effects", {}),
		},
		visual,
		stats.get("impact") as AudioStream,
		stats.get("impact_flesh") as AudioStream,
	)
	return bullet
