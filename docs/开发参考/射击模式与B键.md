# 射击模式与 B 键

v1.90 实现。武器可以在 `.tres` 里声明“特殊射击模式”，游戏中按 **B** 在允许的模式间切换。

---

## 1. 模式

`WeaponData.FireMode`：

| 值 | 模式 | 说明 |
|---:|---|---|
| 0 | `SEMI` 半自动 | 点一下打一发 |
| 1 | `AUTO` 全自动 | 按住持续射击 |
| 2 | `DOUBLE` 双击发 | 一次扣 2 发，两发弹丸同时出膛（双管） |

每把武器独自记忆模式，存在 `WeaponState.fire_mode` 里，切枪/存档/读档都会保留。

## 2. `.tres` 字段

```gdscript
# 总开关：没有它，B 完全不起作用
has_special_fire_mode = true

# 允许 单发 <-> 连发（AK 等）
can_toggle_single_auto = true

# 允许 单发 <-> 双击发（双管）
can_toggle_single_double = true
```

规则：

- `has_special_fire_mode = false` → 不能切，模式按 `auto_fire` 推导
- 两个子开关都开 → 按 `SEMI → AUTO → DOUBLE` 的顺序循环
- 只开一个 → 只在该子开关的两种模式间切换
- 默认模式由 `auto_fire` 决定：
  - `auto_fire = true` 默认全自动
  - `auto_fire = false` 默认半自动
- 配件 `fire_mode_override` 仍然优先：装 `FULL_AUTO` 强制全自动、`SEMI` 强制半自动

### 现有配置

| 武器 | 配置 |
|---|---|
| AK-47 | `has_special_fire_mode = true`，`can_toggle_single_auto = true`，默认全自动 |
| 双管霰弹枪 | `has_special_fire_mode = true`，`can_toggle_single_double = true`，默认半自动 |
| 手枪 / 泵动霰弹枪 / 栓动步枪 | 不开放特殊模式 |

## 3. B 键

- 默认绑定 **B**，可在 `设置 → 按键` 里改（动作 id `fire_mode`）
- `WeaponController` 在鼠标捕获时处理 B（换弹中也能切，下一次开火生效）
- 切换后 HUD 右侧显示当前模式：

```text
双击发  [B]
```

- 武器详情/物品信息里的“射击模式”会显示 `半自动 / 全自动 / 双击发`

## 4. 双击发（双管）行为

按一次开火：

- 扣 **2 发**弹匣（弹匣只剩 1 发时只打 1 发）
- 生成 **2 组**弹丸；每组仍按弹药的 `pellets_per_shot` 计算（霰弹就是两组 8 颗）
- 耐久消耗 ×2
- 枪声/后坐/抛壳只触发一次（两发同一瞬间出膛）
- 两发用同一瞬间的准星方向，不会因为第一发后坐导致第二发偏掉

## 5. 加新武器

```gdscript
# 单发/连发武器
auto_fire = true
has_special_fire_mode = true
can_toggle_single_auto = true

# 双管/双击发武器
auto_fire = false
max_ammo = 2
has_special_fire_mode = true
can_toggle_single_double = true
```

其他武器保持默认（两个子开关 false），B 不会产生效果。

## 6. 代码位置

| 文件 | 作用 |
|---|---|
| `scripts/data/weapon_data.gd` | `FireMode`、三个开关字段 |
| `scripts/data/weapon_state.gd` | `fire_mode` 持久化 |
| `scripts/services/attachment_service.gd` | 有效模式解析、显示名 |
| `scripts/entities/weapon_controller.gd` | B 输入、模式列表、双击发开火 |
| `scripts/ui/hud.gd` | HUD 右下角模式标签 |
| `scripts/ui/item_info_panel.gd` / `weapon_info_panel.gd` | 详情显示模式 |
| `scripts/services/settings.gd` | `fire_mode` 可重绑 |

## 7. 测试

`FireModeRunner`（17 项）：

```text
[PASS] fire_mode 动作存在、B 默认绑定
[PASS] AK 配置/默认全自动/模式列表/切换
[PASS] 手枪没有特殊模式
[PASS] 双管配置/默认单发/切到双击发
[PASS] 双击发扣 2 发、耐久 ×2、生成额外弹丸
[PASS] 切枪后模式保留
[PASS] WeaponState 保存 fire_mode
```
