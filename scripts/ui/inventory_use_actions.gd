class_name InventoryUseActions
extends RefCounted

# 背包消耗品使用：治疗、解除状态、手术恢复黑肢。


static func use_consumable(p, index: int) -> void:
	if p._player == null or index < 0 or index >= p._player.inventory.items.size():
		return
	var stack: ItemStack = p._player.inventory.items[index]
	if stack == null or not (stack.item is ConsumableData):
		return
	var consumable := stack.item as ConsumableData
	var health: HealthComponent = p._player.get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		return
	var status: DamageController = p._player.get_node_or_null("DamageController") as DamageController
	var can_cure := status != null and (
		(consumable.cure_bleed and status.has_effect("bleed")) or
		(consumable.cure_burn and status.has_effect("burn")) or
		(consumable.cure_poison and status.has_effect("poison")) or
		(consumable.cure_emp and status.has_effect("emp"))
	)
	if health.current_health >= health.max_health and health.has_blacked_part() == false and not can_cure:
		p._status("生命已满，不需要使用。")
		return

	var restored := 0
	if consumable.restore_blacked_parts > 0:
		if not health.has_blacked_part():
			p._status("没有黑肢，不需要手术。")
			return
		for i in range(consumable.restore_blacked_parts):
			if health.restore_blacked_part(consumable.surgery_restore_ratio):
				restored += 1
		if restored <= 0:
			p._status("没有可手术的黑肢。")
			return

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
	if stack.count <= 0:
		p._player.inventory.items.remove_at(index)
	p._player.inventory.inventory_changed.emit()
	p._refresh_all()
	if restored > 0:
		p._status("使用 %s，修复 %d 个黑肢。" % [consumable.display_name, restored])
	elif not cured.is_empty():
		p._status("使用 %s，解除%s。" % [consumable.display_name, "、".join(cured)])
	else:
		p._status("使用 %s，恢复 %.0f 生命。" % [consumable.display_name, consumable.heal_amount])
