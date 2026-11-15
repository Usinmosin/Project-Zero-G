# Tab 界面与快捷物品栏

v1.53 实现。

---

## 1. Tab 布局

```text
┌────────────────────────────────────────────────────┐
│ 装备 / 背包                         [关闭]          │
├────────────────────────────────────────────────────┤
│ [技能] [改造情况] [日志]  ← 顶部标签                │
├───────────────────────────┬────────────────────────┤
│ 左侧（可滚动）            │ 右侧                   │
│  武器槽 / 服装护甲        │  背包容量              │
│  健康状态                 │  背包列表              │
│                           │                        │
└───────────────────────────┴────────────────────────┘
│ [卸下当前手持]                                    │
└────────────────────────────────────────────────────┘
```

- 左侧：装备 + 健康状态，向下滚动可看完整部位
- 右侧：背包列表
- 顶部标签：
  - 技能：实时技能等级/经验
  - 改造情况：身体改造 + 当前武器配件
  - 日志：技能经验/升级等控制台日志

---

## 2. 日志

新增 Autoload：

```text
GameLog
```

订阅：

```gdscript
EventBus.skill_exp_gained
EventBus.skill_leveled_up
```

日志页显示：

```text
[技能] 射击 +2.0 经验
[技能] 射击 升到 3 级
```

其他系统也可以：

```gdscript
GameLog.add("[系统] ...")
```

最多保留 120 条。

---

## 3. 快捷物品栏

底部 HUD：

```text
1 2 3 4 5 6 7 8 9 0
```

- 每个格子绑定物品 id
- 有图标：显示图标
- 无图标：显示物品名
- 空：显示“空”
- 按数字使用绑定的消耗品
- 快捷栏有绑定物品时，数字键不再切换武器
- 没有绑定时，数字键仍按原武器热键工作

### 绑定方式

局内 Tab 背包 → 右键消耗品 → `绑定快捷栏` → 选择 1-0。

绑定存入：

```gdscript
Profile.quick_items: Array[String]  # 10 格
```

保存/读档、局内快照都会带上。

---

## 4. 相关文件

- `scripts/services/game_log.gd`
- `scripts/services/consumable_use_service.gd`
- `scripts/ui/quick_use_bar.gd`
- `scripts/ui/inventory_panel.gd`
- `scripts/ui/hud.gd`
- `scripts/data/profile.gd`
- `scripts/services/save_system.gd`
- `scripts/services/game_state.gd`
- `scripts/entities/weapon_controller.gd`
- `project.godot`（GameLog autoload）

---

## 5. 测试

`InventoryUIRunner`（10 项）：

- Tab 面板打开
- 新宽度
- 左侧健康状态
- 技能/改造/日志标签
- HUD 弹药/图标在武器上层
- 快捷栏绑定医疗包
- 快捷栏识别快捷键 1
- 快捷栏使用医疗包回血
- 快捷栏消耗物品
- 日志页显示日志
