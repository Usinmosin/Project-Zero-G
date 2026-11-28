extends Node

# EventBus 是全局单例（Autoload）
# 信号本身不在此脚本内使用，而是供全局其他脚本订阅/触发
# 用 @warning_ignore 抑制 Godot 的 unused_signal 提示

@warning_ignore("unused_signal")
signal enemy_hit()

@warning_ignore("unused_signal")
signal enemy_killed()


@warning_ignore("unused_signal")
signal player_died()

@warning_ignore("unused_signal")
signal resume_requested()

@warning_ignore("unused_signal")
signal quit_requested()


# 【P6】技能获得经验
@warning_ignore("unused_signal")
signal skill_exp_gained(skill_id: String, amount: float)

# 【P6】技能升级
@warning_ignore("unused_signal")
signal skill_leveled_up(skill_id: String, new_level: int)


# 【P8】暂停菜单里“放弃行动，返回基地”：由 RaidSession 接住并回滚档案
@warning_ignore("unused_signal")
signal abandon_raid_requested()


# 【P9】声音事件：枪声/脚步等，敌人听觉订阅
@warning_ignore("unused_signal")
signal noise_emitted(position: Vector3, radius: float, kind: String)


# 使用消耗品成功：快捷栏等 HUD 元素用来做“激活”提示
@warning_ignore("unused_signal")
signal item_used(item_id: String)


# 【v1.23】战斗状态：任意敌人进入追击/攻击/搜索时为 true，全部脱战为 false
@warning_ignore("unused_signal")
signal combat_state_changed(active: bool)
