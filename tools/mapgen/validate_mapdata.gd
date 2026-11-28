extends Node

@export var map_path := "res://data/maps/life_1.tres"


func _ready() -> void:
	var map = load(map_path)
	if map == null:
		print("[FAIL] 读不到 MapData: ", map_path)
		get_tree().quit(1)
		return
	GameState.current_map = map
	var scene := (load(map.scene.resource_path) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	var all_enemies := get_tree().get_nodes_in_group("enemy")
	var enemies := all_enemies.filter(func(e): return not str(e.name).begins_with("Fixed_"))
	var session = get_tree().get_first_node_in_group("raid_session")
	print("地图=", map.id, " 显示名=", map.display_name)
	print("敌人数量=", enemies.size(), " 期望=", map.enemy_count_range)
	print("时限=", session.raid_duration if session != null else -1)
	var ok: bool = enemies.size() >= map.enemy_count_range.x and enemies.size() <= map.enemy_count_range.y
	print("[", "OK" if ok else "FAIL", "] 刷怪数量在 MapData 区间内")
	var dur_ok: bool = session != null and absf(session.raid_duration - map.raid_time_limit) < 0.1
	print("[", "OK" if dur_ok else "FAIL", "] 时限来自 MapData")
	GameState.current_map = null
	get_tree().quit(0 if ok and dur_ok else 1)
