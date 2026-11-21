extends Node3D

# 测试场景用的地面补给：在出生点附近放一把武器和一些子弹。
# 只挂在 main.tscn（灰盒测试图），正式地图可以不加或复制后改参数。

const PICKUP_SCENE := preload("res://scenes/entities/pickup_item.tscn")

@export var weapon_id: String = "pistol_m9"
@export var ammo_id: String = "ammo_9x19"
@export var ammo_count: int = 60
@export var weapon_offset: Vector3 = Vector3(2.0, 0.6, -2.0)
@export var ammo_offset: Vector3 = Vector3(2.8, 0.6, -2.6)

@export_group("测试全物品")
@export var spawn_all_items: bool = false
@export var all_items_origin: Vector3 = Vector3(-12.0, 0.45, 2.0)
@export var all_items_columns: int = 6
@export var all_items_spacing: Vector2 = Vector2(2.2, 1.6)


func _ready() -> void:
	if spawn_all_items:
		_spawn_all_items()
		return
	_spawn_weapon()
	_spawn_ammo()


func _spawn_all_items() -> void:
	var ids := ContentRegistry.all_ids()
	ids.sort()
	var col := 0
	var row := 0
	for full_id in ids:
		var item := ContentRegistry.get_item(full_id)
		if item == null:
			continue
		var stack := ItemStack.new()
		stack.item = item
		stack.count = maxi(item.max_stack, 1)
		if item is WeaponData:
			var wd := item as WeaponData
			stack.weapon_state = WeaponState.new()
			stack.weapon_state.magazine_ammo = wd.max_ammo
			stack.weapon_state.loaded_ammo_id = ContentRegistry.find_ammo_id_for_caliber(wd.caliber)
			stack.weapon_state.current_durability = wd.max_durability
		var offset := all_items_origin + Vector3(
			col * all_items_spacing.x,
			0.0,
			row * all_items_spacing.y
		)
		_spawn(stack, offset)
		col += 1
		if col >= all_items_columns:
			col = 0
			row += 1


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
