extends Node3D

# 测试场景用的地面补给：在出生点附近放一把武器和一些子弹。
# 只挂在 main.tscn（灰盒测试图），正式地图可以不加或复制后改参数。

const PICKUP_SCENE := preload("res://scenes/entities/pickup_item.tscn")

@export var weapon_id: String = "pistol_m9"
@export var ammo_id: String = "ammo_9mm"
@export var ammo_count: int = 60
@export var weapon_offset: Vector3 = Vector3(2.0, 0.6, -2.0)
@export var ammo_offset: Vector3 = Vector3(2.8, 0.6, -2.6)


func _ready() -> void:
	_spawn_weapon()
	_spawn_ammo()


func _spawn_weapon() -> void:
	var wd := ContentRegistry.get_item(weapon_id) as WeaponData
	if wd == null:
		push_warning("GroundLootSpawner: 找不到武器 " + weapon_id)
		return
	var stack := ItemStack.new()
	stack.item = wd
	stack.count = 1
	stack.weapon_state = WeaponState.new()
	stack.weapon_state.magazine_ammo = wd.max_ammo
	stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
	stack.weapon_state.current_durability = wd.max_durability
	_spawn(stack, weapon_offset)


func _spawn_ammo() -> void:
	if ammo_id == "" or ammo_count <= 0:
		return
	var ammo := ContentRegistry.get_item(ammo_id)
	if ammo == null:
		push_warning("GroundLootSpawner: 找不到弹药 " + ammo_id)
		return
	var stack := ItemStack.new()
	stack.item = ammo
	stack.count = ammo_count
	_spawn(stack, ammo_offset)


func _spawn(stack: ItemStack, offset: Vector3) -> void:
	var pickup = PICKUP_SCENE.instantiate()
	add_child(pickup)
	pickup.global_position = global_position + offset
	pickup.setup(stack)
