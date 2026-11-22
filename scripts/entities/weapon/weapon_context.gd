class_name WeaponContext
extends RefCounted

# 武器系统的共享引用与“当前武器”快照。
# 组件只依赖这个对象，不再反向读 WeaponController 的私有字段。
# 控制器负责在切枪/卸下时更新 data/state；inventory/owner 在 _ready 注入一次。

var owner_body: Node3D = null
var camera: Camera3D = null
var muzzle: Marker3D = null
var weapon_view: Node = null
var projectiles: Node3D = null
var recoil: Node = null
var shoot_player: AudioStreamPlayer = null
var shell_drop_player: AudioStreamPlayer = null
var reload_player: AudioStreamPlayer = null
var bolt_player: AudioStreamPlayer = null

# 玩家背包是 @onready 字段：控制器 _ready 时父节点还没执行 _ready，所以懒取
var inventory: Inventory:
	get:
		if owner_body == null:
			return null
		return owner_body.get("inventory") as Inventory

var data: WeaponData = null
var state: WeaponState = null
var aiming: bool = false


func set_weapon(p_data: WeaponData, p_state: WeaponState) -> void:
	data = p_data
	state = p_state


func clear_weapon() -> void:
	data = null
	state = null


func has_weapon() -> bool:
	return data != null and state != null


func capacity() -> int:
	if data == null or state == null:
		return 0
	return AttachmentService.get_effective_mag_capacity(data, state)


func count_inventory_ammo(ammo_id: String) -> int:
	return WeaponAmmoService.count_in_inventory(inventory, ammo_id)


# 黑肢/受伤惩罚；没有 HealthComponent 时给中性值
func limb_penalties() -> Dictionary:
	if owner_body != null:
		var health := owner_body.get_node_or_null("HealthComponent")
		if health != null and health.has_method("get_limb_penalties"):
			return health.get_limb_penalties()
	return {"move_speed": 1.0, "jump": 1.0, "spread": 1.0, "reload": 1.0, "recoil": 1.0}


# 穿着累赘放大散布（最多 ×1.6）
func encumbrance_spread_multiplier() -> float:
	if owner_body == null:
		return 1.0
	var equipment := owner_body.get_node_or_null("EquipmentComponent")
	if equipment == null or not equipment.has_method("get_encumbrance_penalty"):
		return 1.0
	return 1.0 + float(equipment.get_encumbrance_penalty()) * 1.2
