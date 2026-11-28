class_name AccessGate
extends AnimatableBody3D

# 通用门禁：E 开启，可要求门禁卡 / 总等级 / 剧情旗标，三类条件可叠加。
# 原点在门底中心（与 Door 一致），缩放节点改宽高；解锁状态只在本次战局内有效。
# 用法：把 access_gate.tscn 拖到门洞，Inspector 里填条件即可，不需要改代码。
# 条件字段：
#   required_item_id  需要带在身上的物品（默认不消耗；consume_key = true 时开一次扣一个）
#   min_total_level   需要的最低总等级（所有技能等级之和）
#   required_flag     需要的对话/剧情旗标，写 "npc_id:flag" 精确匹配，或只写 flag 匹配任意 NPC

@export var gate_id: String = ""
@export var display_name: String = "门禁"

@export_group("解锁条件")
@export var required_item_id: String = ""
@export var consume_key: bool = false
@export var min_total_level: int = 0
@export var required_flag: String = ""

@export_group("表现")
@export var open_offset: Vector3 = Vector3(0, 3.0, 0)
@export var open_time: float = 0.8
@export var starts_open: bool = false
@export var open_sound: AudioStream = null
@export var denied_sound: AudioStream = null

var _closed_position: Vector3
var _open: bool = false
var _tween: Tween = null


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("access_gate")
	collision_layer = 20   # World(4) | Interactable(16)：能挡玩家，也能被 E 选中
	collision_mask = 0
	_closed_position = position
	_open = starts_open
	if _open:
		position = _closed_position + open_offset
	_refresh_label()


# ==================== 交互接口（Player / HUD 调用） ====================

func get_interact_label() -> String:
	if _open:
		return "已开启 %s" % display_name
	if can_unlock():
		return "开启 %s" % display_name
	return "%s · %s" % [display_name, get_blocked_reason()]


func get_interact_position() -> Vector3:
	return global_position + Vector3.UP * 1.2


func interact() -> void:
	if _open:
		return
	if not can_unlock():
		_deny()
		return
	unlock()


# 直接开门（条件已满足时；返回是否真的开了）
func unlock() -> bool:
	if _open:
		return false
	if consume_key and required_item_id != "":
		_consume_item(required_item_id)
	_open = true
	_play_sound(open_sound)
	_refresh_label()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", _closed_position + open_offset, maxf(open_time, 0.01))
	return true


func is_open() -> bool:
	return _open


# ==================== 条件判定 ====================

func can_unlock(profile: Profile = null) -> bool:
	return get_blocked_reason(profile) == ""


# 返回第一个不满足的条件说明；空字符串 = 可以开
func get_blocked_reason(profile: Profile = null) -> String:
	var p := _profile(profile)
	if min_total_level > 0:
		var level := _total_level(p)
		if level < min_total_level:
			return "总等级不足（需要 %d，当前 %d）" % [min_total_level, level]
	if required_item_id != "" and _count_item(required_item_id, p) <= 0:
		return "需要 %s" % _item_name(required_item_id)
	if required_flag != "" and not _has_flag(p, required_flag):
		return "尚未解锁"
	return ""


func _profile(profile: Profile) -> Profile:
	if profile != null:
		return profile
	return GameState.profile


func _item_name(item_id: String) -> String:
	var item := ContentRegistry.get_item(item_id)
	return item.display_name if item != null else item_id


func _total_level(p: Profile) -> int:
	var system := get_tree().get_first_node_in_group("skill_system") as SkillSystem
	if system != null:
		return system.get_total_level()
	if p == null or typeof(p.skills) != TYPE_DICTIONARY:
		return 0
	var total := 0
	for skill_id in p.skills:
		var entry = p.skills[skill_id]
		if typeof(entry) == TYPE_DICTIONARY:
			total += int(entry.get("level", 0))
	return total


func _count_item(item_id: String, p: Profile) -> int:
	var player := _player()
	if player != null:
		var inv = player.get("inventory")
		var stack_list = inv.get("items") if inv != null else null
		if stack_list is Array:
			var total := 0
			for stack in stack_list:
				if stack != null and stack.item != null and stack.item.id == item_id:
					total += int(stack.count)
			if total > 0:
				return total
	if p == null:
		return 0
	var carried := 0
	for stack in p.backpack:
		if stack != null and stack.item != null and stack.item.id == item_id:
			carried += int(stack.count)
	return carried


func _has_flag(p: Profile, flag: String) -> bool:
	if p == null or typeof(p.dialogue_flags) != TYPE_DICTIONARY:
		return false
	var wanted_npc := ""
	var wanted_flag := flag
	if flag.contains(":"):
		wanted_npc = flag.get_slice(":", 0)
		wanted_flag = flag.get_slice(":", 1)
	for npc_id in p.dialogue_flags:
		if wanted_npc != "" and str(npc_id) != wanted_npc:
			continue
		var flags = p.dialogue_flags[npc_id]
		if typeof(flags) != TYPE_DICTIONARY:
			continue
		if flags.has(wanted_flag) and bool(flags[wanted_flag]):
			return true
	return false


func _consume_item(item_id: String) -> void:
	var player := _player()
	if player != null:
		var inv = player.get("inventory")
		if inv != null and inv.has_method("remove_item") and inv.remove_item(item_id, 1):
			return
	var p := _profile(null)
	if p == null:
		return
	for i in range(p.backpack.size()):
		var stack: ItemStack = p.backpack[i]
		if stack != null and stack.item != null and stack.item.id == item_id and stack.count > 0:
			stack.count -= 1
			if stack.count <= 0:
				p.backpack.remove_at(i)
			return


# ==================== 表现 ====================

func _player() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player")


func _deny() -> void:
	_play_sound(denied_sound)
	print("[门禁] %s 打不开：%s" % [display_name, get_blocked_reason()])


func _play_sound(stream: AudioStream) -> void:
	if stream == null or not is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.unit_size = 10.0
	player.max_distance = 60.0
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func _refresh_label() -> void:
	var label := get_node_or_null("Label3D") as Label3D
	if label != null:
		label.text = display_name
