class_name HealthComponent
extends Node

# 通用生命组件：负责当前血量、护甲减伤、简单部位倍率。
# 玩家挂一个；未来敌人也可以复用（目前敌人用自己的简单血量）。
# armor 来自同级的 EquipmentComponent（服装/头盔/弹挂的 GearData.armor_value 总和）。

signal health_changed(current: float, maximum: float)
signal damaged(raw_amount: float, applied_amount: float)
signal died()

@export var max_health: float = 100.0
@export var armor_provider_path: NodePath = ^"../EquipmentComponent"

@export_group("护甲")
@export var armor_softness: float = 50.0       # 减伤 = armor / (armor + softness)
@export var max_armor_reduction: float = 0.75  # 再厚的甲也最多减 75%

@export_group("部位伤害")
@export var use_hit_zones: bool = true
@export var head_height: float = 1.5           # 命中点局部 y >= 这个值算头部
@export var leg_height: float = 0.55           # 命中点局部 y <= 这个值算腿部
@export var head_multiplier: float = 2.0
@export var leg_multiplier: float = 0.75

var current_health: float = 0.0
var is_dead: bool = false

var _armor_provider: EquipmentComponent = null


func _ready() -> void:
	current_health = max_health
	_armor_provider = get_node_or_null(armor_provider_path) as EquipmentComponent


func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, _hit_direction: Vector3 = Vector3.ZERO) -> float:
	if is_dead or amount <= 0.0:
		return 0.0

	var zone_multiplier := _hit_zone_multiplier(hit_position)
	var armor := get_armor_value()
	var reduction := 0.0
	if armor > 0.0:
		reduction = minf(armor / (armor + maxf(armor_softness, 1.0)), max_armor_reduction)

	var applied := amount * zone_multiplier * (1.0 - reduction)
	current_health = maxf(current_health - applied, 0.0)

	health_changed.emit(current_health, max_health)
	damaged.emit(amount, applied)

	if current_health <= 0.0:
		is_dead = true
		died.emit()
	return applied


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	current_health = minf(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


func reset() -> void:
	is_dead = false
	current_health = max_health
	health_changed.emit(current_health, max_health)


func get_armor_value() -> float:
	if _armor_provider == null:
		_armor_provider = get_node_or_null(armor_provider_path) as EquipmentComponent
	if _armor_provider == null:
		return 0.0

	var total := 0.0
	for stack in _armor_provider.get_equipped_stacks():
		var gear := stack.item as GearData
		if gear != null:
			total += gear.armor_value
	return total


func get_armor_reduction() -> float:
	var armor := get_armor_value()
	if armor <= 0.0:
		return 0.0
	return minf(armor / (armor + maxf(armor_softness, 1.0)), max_armor_reduction)


func _hit_zone_multiplier(hit_position: Vector3) -> float:
	if not use_hit_zones or hit_position == Vector3.ZERO:
		return 1.0
	var body := get_parent() as Node3D
	if body == null:
		return 1.0
	var local_y := body.to_local(hit_position).y
	if local_y >= head_height:
		return head_multiplier
	if local_y <= leg_height:
		return leg_multiplier
	return 1.0
