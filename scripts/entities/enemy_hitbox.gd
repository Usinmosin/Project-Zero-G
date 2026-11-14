class_name EnemyHitbox
extends StaticBody3D

# 单个部位命中盒：把伤害转发给 Enemy，并带上明确部位。
# 每个 Hitbox 是独立 StaticBody3D，投射物命中后能知道打的是头/胸/腿。

@export var body_part: String = "thorax"

var _enemy: Enemy = null


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	_enemy = get_parent().get_parent() as Enemy
	if _enemy == null:
		push_warning("EnemyHitbox: 找不到父级 Enemy，部位=" + body_part)


func take_damage(amount: float, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _enemy != null:
		_enemy.take_damage_part(amount, body_part, hit_position, hit_direction)


func take_damage_typed(amount: float, damage_profile: Dictionary, hit_position: Vector3 = Vector3.ZERO, hit_direction: Vector3 = Vector3.ZERO) -> void:
	if _enemy != null:
		_enemy.take_damage_part_typed(amount, body_part, damage_profile, hit_position, hit_direction)


func get_interact_label() -> String:
	return _enemy.get_interact_label() if _enemy != null else ""


func get_interact_position() -> Vector3:
	return _enemy.get_interact_position() if _enemy != null else global_position
