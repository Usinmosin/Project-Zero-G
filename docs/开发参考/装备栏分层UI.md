# 装备栏分层 UI

v1.75 实现。基地「穿着」区不再是一格一件，而是按 **身体部位** 展示当前穿了几层、每件是什么。

---

## 1. 布局

6 个部位卡片（3 列 × 2 行）：

```text
头部   1 层  累赘 2      躯干   2 层  累赘 6      手臂   0 层  累赘 0
 基础 拾荒者头盔          挂载 小型弹挂             未穿戴
                          外套 轻型防弹衣
腿部   1 层  累赘 2      脚部   0 层  累赘 0      手部   1 层  累赘 1
 基础 拾荒者护腿          未穿戴                   基础 拾荒者手套
```

- 部位：头 / 躯干 / 手臂 / 腿 / 脚 / 手
- 层名：0 贴身 / 1 基础 / 2 外套 / 3 挂载
- 排序：外层在上（挂载 → 外套 → 基础 → 贴身）
- 累赘：该部位所有覆盖衣服的 `GearData.get_encumbrance_for()` 相加；≥4 显示黄色，≥8 显示红色
- 一件衣服覆盖多个部位时，会同时出现在多张卡里（例如重型防护服出现在头/躯干/手臂/腿）

---

## 2. 交互

| 操作 | 效果 |
|---|---|
| 鼠标悬停 | 物品行高亮；名字直接显示在行内，tooltip 给层/覆盖/护甲/耐久/累赘 |
| 左键拖动 | 拖起这一件（`{"source":"gear","slot_id":...}`），可拖回仓库/背包/其它部位 |
| 双击 | 直接卸下到仓库 |
| 右键 | 二级菜单：卸下装备 / 修理 / 查看 / 丢弃（容器衣服多「打开容器」） |
| 从仓库/背包拖到部位卡 | 按 `gear_slot` 自动放进对应槽；不覆盖该部位的衣服、弹药会被拒绝 |

拖拽与右键全部复用基地已有的逻辑：

- `_unequip_gear_to_stash(slot_id)`：双击/菜单卸下
- `_open_context(stack, "gear:" + slot_id, -1)`：右键菜单
- `_on_gear_dropped(slot_id, data)`：真正落槽（校验槽位 + `EquipmentRules.can_accept`）

---

## 3. 代码

| 文件 | 作用 |
|---|---|
| `scripts/base/gear_part_view.gd` | 部位卡：标题、层数、累赘、物品行列表、接收拖放 |
| `scripts/base/gear_layer_chip.gd` | 单件物品行：tooltip、悬停高亮、拖动、双击、右键 |
| `scenes/ui/gear_part.tscn` | 部位卡布局 |
| `BaseScreen._build_gear_slots/_refresh_gear` | 建 6 张卡、按 `GameState.profile.equipment` 聚合 |
| `GearData.covers_display_part()` | 判断一件衣服是否覆盖某个 CDDA 部位（没有 `covers` 的旧装备按 `gear_slot` 兜底） |

旧 `scenes/ui/gear_slot.tscn` / `GearSlotView` 仍保留，但基地不再使用。

---

## 4. 注意

- 部位卡只负责显示和转发；真正的装备规则仍在 `EquipmentRules`（例如重型防护服仍会锁头盔/手/腿槽）
- 双击卸下的是**那件装备本身**，不是"某一层"——同一件出现在多个部位时，从任意一张卡卸都会整件脱下
- 累赘显示是该部位当前衣服的合计，和 `EquipmentComponent.get_encumbrance()` 的算法一致（命中盒部位映射：头→head、躯干→thorax、手臂→left_arm、腿/脚→left_leg、手→left_arm）
- 新增身体部位：在 `BaseScreen.GEAR_PARTS` / `PART_HIT` 和 `GearPartView.PART_LABELS` 里各加一项即可

---

## 5. 测试

`EquipmentLayersRunner`（37 项）：

- 6 张部位卡、中文名
- 头部 1 层/累赘 2、躯干 2 层/累赘 6、空部位 0 层
- 物品行显示名字、tooltip 含名字与层、悬停高亮
- 拖动数据带 `gear` 来源 / 真实槽位 / 物品实例
- 双击卸下回仓库、层数归零
- 右键菜单包含「卸下装备 / 查看」
- 拖到部位卡：衣服可放、弹药拒绝、不覆盖该部位的衣服拒绝、放入后进对应槽
- 重型防护服同时覆盖头/手臂/腿，不覆盖手
