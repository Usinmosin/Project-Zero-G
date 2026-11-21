# NPC 商人与好感度

本文档讲：基地的两个 NPC 商人、各自的货架、好感度、解锁条件，以及怎么用静态数据加 NPC / 加商品 / 换立绘。

---

## 1. 现在的两个 NPC

| NPC | id | 定位 | 货架 |
|---|---|---|---|
| 军需官 · 铁砧 | `quartermaster` | 武器 / 弹药 / 装备 | 手枪、9×19mm、AK-47、7.62×39mm、头盔、弹挂、防弹衣 |
| 医疗官 · 白鸦 | `medic` | 医疗 / 药品 | 绷带、医疗包、急救针 |

入口：**基地顶栏 → 商人**。面板左边是 NPC 列表、立绘框、好感度；右边是该 NPC 的商品和收购列表。

数据文件：

```
data/npcs/
├── quartermaster.tres          # NpcData
├── medic.tres                  # NpcData
└── entries/                    # NpcShopEntryData（每个商品一条）
	├── quartermaster_pistol_m9.tres
	├── quartermaster_ammo_9x19.tres
	├── ...
	└── medic_stim_pack.tres
```

`ContentRegistry` 启动时自动扫描 `data/npcs/**`，只注册 `NpcData`；`entries` 里的条目文件会被忽略（只作为引用）。

---

## 2. 立绘

- 两个商人现在都有 CC0 开源立绘：`sprites/npcs/quartermaster.png`、`sprites/npcs/medic.png`
  - 来源：**Cyberpunk Portraits** by Hyptosis，CC0/公有领域（https://opengameart.org/content/cyberpunk-portraits）
  - 从原始 8 头像表格里裁出，去白底后 3 倍最近邻放大到 288×288
  - 授权记录见 `docs/素材来源与授权.md`
- `NpcData.portrait` 指向贴图；面板自动隐藏“立绘占位”，按 `keep aspect covered` 填满框
- 立绘框尺寸 310×250 左右，建议方图/竖图；换图只替换 PNG 或改 `portrait` 字段，不用改 UI 代码
- 没有 `portrait` 的 NPC 仍显示占位框，方便以后加新商人

---

## 2.1 货架分类

商人面板的商品/收购列表上方有分类条（全部 / 武器 / 弹药 / 医疗 / 装备 / 配件 / 材料 / 工具 / 改造 / 战利品），
可按分类过滤、按分类/名称/价值/重量/数量排序。

- 与仓库/背包的分类偏好**互相独立**：商人里筛“弹药”不会改仓库的筛选
- 同一条分类同时作用于「商品」和「收购」列表
- 行首带 `[分类]` 标签、按分类着色，和物品列表一致

---

## 3. 好感度

- 每个 NPC 独立，存在 `Profile.npc_affinity`（`{npc_id: int}`），随存档保存
- 初始 0，上限 `NpcData.max_affinity`（默认 10）
- 获取方式：
  - **成功撤离**：每个 NPC +`affinity_per_extraction`（默认 1）
  - **在该 NPC 买卖**：每笔 +`affinity_per_trade`（默认 1）
- 面板显示好感度进度条与 `N / 10`
- 好感度影响商品解锁，不直接影响价格（价格比例在 NPC 数据里）

> 旧存档没有 `npc_affinity` 字段时会自动变成空字典，所有 NPC 好感度为 0，不会坏档。

---

## 4. 商品解锁条件

每个 `NpcShopEntryData` 可以配：

| 字段 | 默认 | 说明 |
|---|---|---|
| `item` | 空 | 卖什么物品（ItemData / WeaponData / AmmoData / GearData） |
| `price_multiplier` | 1.0 | 这个条目额外加价倍率 |
| `min_affinity` | 0 | 需要的好感度 |
| `required_map_id` | 空 | 需要已解锁的地图 id；空=不限制 |
| `unlock_hint` | 空 | 锁定时显示的自定义提示；空=自动生成 |

满足全部条件才能购买。锁定商品显示为灰色“购买”按钮，并显示原因。

当前示例：

- 军需官：AK-47 / 7.62×39mm 需要好感度 **2**；弹挂 **1**；防弹衣 **3**
- 医疗官：急救针需要好感度 **2**

好感度主要通过撤离和交易提升，所以先买基础物品/多撤离几次，才能解锁高级货。

---

## 5. 价格

每个 NPC 有自己的比例：

```
买价 = ceil(item.base_value × NpcData.buy_ratio × entry.price_multiplier)
卖价 = floor(item.base_value × NpcData.sell_ratio)
```

默认：

| NPC | buy_ratio | sell_ratio |
|---|---|---|
| 军需官 | 1.5 | 0.7 |
| 医疗官 | 1.35 | 0.65 |

- 弹药一次买 30 发；其它一次买 1 个
- 买武器是满弹匣 + 正确口径 + 满耐久
- 可堆叠物品会自动和仓库同类合并
- 最低价 5（买）/ 1（卖），写在 `NpcData` 里

---

## 6. 收购偏好

`NpcData.buy_types` 是 `ItemType` 数组：

- 军需官：`[4, 1, 5]` = 武器、弹药、装备
- 医疗官：`[2]` = 医疗

`[]` 表示什么都收。收购列表只显示符合条件的仓库物品。

ItemType 枚举：0 材料 / 1 弹药 / 2 医疗 / 3 战利品 / 4 武器 / 5 装备。

---

## 7. 加一个新 NPC（纯数据）

1. 在 `data/npcs/entries/` 为它的商品建 `NpcShopEntryData.tres`
   - 拖物品、填 `min_affinity` / `price_multiplier` / `unlock_hint`
2. 在 `data/npcs/` 新建 `NpcData.tres`
   - 填 `id`、`order`（列表排序）、`display_name`、`title`、`description`、`accent_color`
   - `portrait` 先留空
   - `shop_entries` 把条目拖进去（数组顺序就是显示顺序）
   - `buy_ratio` / `sell_ratio` / `buy_types`
   - `max_affinity` / `affinity_per_trade` / `affinity_per_extraction`
3. 保存，重启游戏；面板自动多一个按钮，不需要改代码

---

## 8. 给现有 NPC 加一件商品

1. 新建 `NpcShopEntryData.tres`（放 `entries/`）
2. 把对应 `NpcData.shop_entries` 数组加一项，拖入条目
3. 保存重启；商品出现在该 NPC 货架
4. 如果设了 `min_affinity`，好感度不够时显示锁定

---

## 9. 医疗物品现状

`bandage`（绷带）、`medkit`（医疗包）、`stim_pack`（急救针）已经改成 `ConsumableData`：

| 物品 | 回血 |
|---|---|
| 绷带 | 20 |
| 医疗包 | 50 |
| 急救针 | 80 |

- 局内 Tab 背包右键 → **使用**，调用 `HealthComponent.heal()`
- 生命已满时不会消耗
- `use_time` 字段先保留/展示，实际使用目前是立即生效
- 深色/详情见 `docs/开发参考/物品右键菜单与消耗品.md`

---

## 10. 常见问题

| 现象 | 排查 |
|---|---|
| 商人面板没有 NPC | `data/npcs` 下有 NpcData 吗；id 是否为空/重复；控制台看 `ContentRegistry` NPC 数量 |
| 商品不显示 | `shop_entries` 是否拖了条目；条目 `item` 是否为空 |
| 商品一直锁定 | `min_affinity` / `required_map_id`；好感度是否够；看锁定原因 |
| 改了好感度没保存 | 交易只改内存；出击/退出/手动保存才写盘；撤离成功会立即写 |
| 立绘不显示 | `portrait` 是否为空；图片是否导入；占位框是否还在 |
| 卖不了东西 | 该 NPC 的 `buy_types` 是否包含物品类型；物品是否在仓库（背包先转移） |
| 加新 NPC 顺序不对 | 改 `order`（小的在前），相同 order 按 id 排 |

---

## 11. 与 Mod / 后续

- NPC 数据走 `data/npcs`，未来 Mod 内容包可以用同样的结构加载
- 好感度任务、对话、库存/限购、动态价格都可以在 NpcData 上继续扩展
- 当前经济总规则见 `docs/开发参考/经济与商店.md`
