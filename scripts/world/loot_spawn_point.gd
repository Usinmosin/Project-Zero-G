class_name LootSpawnPoint
extends Node3D

# 区域物资刷新点：挂不同的 LootPoolData.tres 控制物资池/贵重率/数量。
# 场景只负责位置；生成后把地面物品散落在半径内。

const PICKUP_SCENE := preload("res://scenes/entities/pickup_item.tscn")

@export var pool: LootPoolData
@export var spawn_radius: float = 1.6
@export var spawn_height: float = 0.35
@export var spawn_on_ready: bool = true
@export var marker_color: Color = Color(0.25, 0.65, 0.9, 0.5)

@export_group("实例覆盖（留空/-1 用池子默认）")
@export var loot_table_override: LootTableData
@export var valuable_table_override: LootTableData
@export var valuable_chance_override: float = -1.0
@export var count_multiplier_override: float = -1.0
@export var max_total_stacks_override: int = -1
@export var empty_chance_override: float = -1.0

var spawned_stacks: Array[ItemStack] = []


func _effective_pool() -> LootPoolData:
	var p := LootPoolData.effective(
		pool, loot_table_override, valuable_table_override,
		valuable_chance_override, count_multiplier_override,
		max_total_stacks_override, empty_chance_override,
	)
	var mods := TurnService.get_current_loot_modifiers()
	p.count_multiplier *= float(mods.get("count_mult", 1.0))
	p.valuable_chance = clampf(p.valuable_chance * float(mods.get("valuable_mult", 1.0)), 0.0, 1.0)
	return p


func _ready() -> void:
	add_to_group("loot_spawn")
	if spawn_on_ready:
		# _ready 期间父节点还在搭建子节点，直接 add_child 会失败；延后一帧生成。
		spawn_loot.call_deferred()


func spawn_loot() -> void:
	var effective := _effective_pool()
	if effective.loot_table == null:
		return
	for stack in LootService.roll_pool(effective):
		if stack == null or stack.item == null:
			continue
		spawned_stacks.append(stack)
		var pickup = PICKUP_SCENE.instantiate()
		add_child(pickup)
		var angle := randf() * TAU
		var radius := sqrt(randf()) * spawn_radius
		pickup.global_position = global_position + Vector3(cos(angle) * radius, spawn_height, sin(angle) * radius)
		pickup.setup(stack)


func get_pool_name() -> String:
	return pool.display_name if pool != null else "空物资池"
