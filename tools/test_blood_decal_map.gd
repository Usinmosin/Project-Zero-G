extends Node


func _ready() -> void:
	var map := (load("res://scenes/maps/life_1.tscn") as PackedScene).instantiate()
	add_child(map)
	await get_tree().create_timer(0.4).timeout
	var enemy := get_tree().get_first_node_in_group("enemy") as Enemy
	if enemy == null:
		print("[map] no enemy")
		get_tree().quit(1)
		return
	print("[map] enemy=", enemy.global_position, " scene=", get_tree().current_scene)
	var from := enemy.global_position + Vector3.UP * 0.95
	var q := PhysicsRayQueryParameters3D.create(from, enemy.global_position + Vector3.DOWN * 4.0, 4)
	var hit: Dictionary = enemy.get_world_3d().direct_space_state.intersect_ray(q)
	print("[map] ray4=", hit)
	enemy.take_damage(1.0, enemy.global_position + Vector3.UP * 0.8, Vector3(1, 0, 0))
	await get_tree().create_timer(0.15).timeout
	print("[map] fx=", get_tree().get_nodes_in_group("blood_fx").size())
	var decals := get_tree().get_nodes_in_group("blood_decals")
	print("[map] decals=", decals.size())
	for decal in decals:
		print("  decal=", decal.global_position, " children=", decal.get_child_count())
	get_tree().quit(0)
