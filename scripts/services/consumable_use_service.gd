class_name ConsumableUseService

# 消耗品使用逻辑：背包右键与快捷栏共用。


static func use(player: Node, stack: ItemStack) -> String:
	if player == null or stack == null or not (stack.item is ConsumableData):
		return ""
	var consumable := stack.item as ConsumableData
	var health: HealthComponent = player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return ""
	var status: DamageController = player.get_node_or_null("DamageController") as DamageController
	var can_cure := status != null and (
		(consumable.cure_bleed and status.has_effect("bleed")) or
		(consumable.cure_burn and status.has_effect("burn")) or
		(consumable.cure_poison and status.has_effect("poison")) or
		(consumable.cure_emp and status.has_effect("emp"))
	)
	if health.current_health >= health.max_health and health.has_blacked_part() == false and not can_cure:
		return "生命已满，不需要使用。"

	var restored := 0
	if consumable.restore_blacked_parts > 0:
		if not health.has_blacked_part():
			return "没有黑肢，不需要手术。"
		for i in range(consumable.restore_blacked_parts):
			if health.restore_blacked_part(consumable.surgery_restore_ratio):
				restored += 1
		if restored <= 0:
			return "没有可手术的黑肢。"

	health.heal(consumable.heal_amount)
	var cured: Array[String] = []
	if status != null:
		if consumable.cure_bleed:
			status.clear_effect("bleed")
			cured.append("流血")
		if consumable.cure_burn:
			status.clear_effect("burn")
			cured.append("燃烧")
		if consumable.cure_poison:
			status.clear_effect("poison")
			cured.append("中毒")
		if consumable.cure_emp:
			status.clear_effect("emp")
			cured.append("EMP")
	EventBus.skill_exp_gained.emit("medical", 20.0)
	stack.count -= 1
	if stack.count <= 0 and player.inventory != null:
		player.inventory.items.erase(stack)
	if player.inventory != null:
		player.inventory.inventory_changed.emit()
	var message := ""
	if restored > 0:
		message = "使用 %s，修复 %d 个黑肢。" % [consumable.display_name, restored]
	elif not cured.is_empty():
		message = "使用 %s，解除%s。" % [consumable.display_name, "、".join(cured)]
	else:
		message = "使用 %s，恢复 %.0f 生命。" % [consumable.display_name, consumable.heal_amount]
	EventBus.item_used.emit(consumable.id)
	return message
