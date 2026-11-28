extends Node3D

# 手持投掷物 + 悬停绑定服务的最小验证。


func _ready() -> void:
	var player := (load("res://scenes/entities/player.tscn") as PackedScene).instantiate()
	add_child(player)
	await get_tree().process_frame

	var stack := ItemStack.new()
	stack.item = load("res://data/items/throwables/type67_grenade.tres")
	stack.count = 2
	player.inventory.items.append(stack)

	var hand := player.get_node("ThrowableHandController") as ThrowableHandController
	var view := player.get_node("Head/Camera3D/HeldThrowableView") as HeldThrowableView
	var hold_message := hand.hold(stack)
	print("[hand] hold='", hold_message, "' holding=", hand.is_holding(), " view=", view.visible)
	var before := stack.count
	var throw_message := hand.throw_held()
	await get_tree().physics_frame
	print("[hand] throw='", throw_message, "' count=", before, "->", stack.count,
		" holding=", hand.is_holding(), " grenades=", get_tree().get_nodes_in_group("thrown_grenade").size())

	await get_tree().create_timer(1.0).timeout
	var second_throw := hand.throw_held()
	await get_tree().physics_frame
	print("[hand] last throw='", second_throw, "' count=", stack.count, " holding=", hand.is_holding())

	var bind_message := QuickBindService.bind(GameState.profile, stack, 1)
	print("[bind] '", bind_message, "' slot1=", GameState.profile.quick_items[1])

	# 快捷栏按数字：拿起，不直接消耗
	hand.release()
	var bar := QuickUseBar.new()
	add_child(bar)
	await get_tree().process_frame
	bar.refresh()
	var before_use := stack.count
	bar.use_slot(1)
	print("[bar] holding=", hand.is_holding(), " count=", before_use, "->", stack.count)
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0)
