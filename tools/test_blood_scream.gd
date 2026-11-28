extends Node

# 受击血雾/惨叫验证：Godot --headless --path . res://tools/test_blood_scream.tscn


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	var humanoid := (load("res://scenes/entities/enemy.tscn") as PackedScene).instantiate()
	humanoid.enemy_data = load("res://data/enemies/melee_scav.tres")
	add_child(humanoid)
	await get_tree().process_frame
	await get_tree().process_frame
	var before := get_tree().get_nodes_in_group("blood_fx").size()
	humanoid.take_damage(10.0, humanoid.global_position + Vector3.UP * 1.1, Vector3(1, 0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	var after := get_tree().get_nodes_in_group("blood_fx").size()
	print("[blood] before=", before, " after=", after, " blood_amount=", humanoid.enemy_data.blood_amount)
	var scream := humanoid.get_node_or_null("ScreamSound") as AudioStreamPlayer3D
	print("[scream] player=", scream != null, " playing=", scream.playing if scream != null else false,
		" pitch=", scream.pitch_scale if scream != null else -1.0,
		" stream=", scream.stream.resource_path if scream != null and scream.stream != null else "none")
	# 第二发，确认变体/音高会变
	await get_tree().create_timer(0.6).timeout
	humanoid.take_damage(10.0, humanoid.global_position + Vector3.UP * 1.0, Vector3(0, 0, 1))
	await get_tree().process_frame
	print("[scream2] playing=", scream.playing if scream != null else false,
		" pitch=", scream.pitch_scale if scream != null else -1.0,
		" stream=", scream.stream.resource_path if scream != null and scream.stream != null else "none")

	# 机械体：不应有血/惨叫
	var drone := (load("res://scenes/entities/enemy.tscn") as PackedScene).instantiate()
	drone.enemy_data = load("res://data/enemies/drone_scav.tres")
	add_child(drone)
	await get_tree().process_frame
	var b2 := get_tree().get_nodes_in_group("blood_fx").size()
	drone.take_damage(10.0, drone.global_position + Vector3.UP, Vector3(1, 0, 0))
	await get_tree().process_frame
	var a2 := get_tree().get_nodes_in_group("blood_fx").size()
	print("[mechanical] before=", b2, " after=", a2, " scream_player=", drone.get_node_or_null("ScreamSound") != null)
	get_tree().quit(0)
