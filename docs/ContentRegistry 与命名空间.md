# ContentRegistry 与命名空间

这是 P10-A/P10-B 的说明：内容注册表从 `ItemDatabase` 抽到 `ContentRegistry`，为 Mod 命名空间和存档兼容打基础。
当前已注册：物品、敌人、地图、NPC、掉落表、装备布局、技能；**ModLoader 尚未实现**。
（v1.19 起 `ItemDatabase` / `NpcDatabase` 两个兼容门面已删除，直接调用 `ContentRegistry`。）

---

## 1. 为什么要做

原来所有物品都用短 id（`pistol_m9`）存在一个全局字典里，两个 Mod 都叫 `pistol_m9` 就会冲突。
现在每个物品都有完整 id：

```
core:pistol_m9
core:ammo_9x19
modid:my_rifle
```

- `core`：官方内容
- 其它前缀：未来 Mod
- 短 id 仍然可用（别名），旧存档/旧代码不会立刻爆

---

## 2. 数据流

```
data/items/*.tres, data/weapons/*.tres
		│  (.tres 里仍然写短 id: pistol_m9)
		▼
ContentRegistry（Autoload）
  full_id = "core:" + item.id
  aliases[item.id] = full_id
		│
		└── SaveSystem
			  写：item_id = "core:pistol_m9"
			  读：完整 id 或旧短 id 都能解析
```

### Autoload 顺序

```
EventBus -> Settings -> SaveSystem -> ContentRegistry
-> GameState -> SceneManager -> MusicManager -> Economy -> ItemUI
```

`ContentRegistry` 是最早扫描内容数据的 Autoload。

---

## 3. 已实现的 API

`ContentRegistry`：

| 方法 | 说明 |
|---|---|
| `register_item(item, p_namespace="core")` | 注册物品，返回是否成功；Mod 未来用 |
| `register_alias(alias, full_id)` | 给完整 id 加别名 |
| `canonical_id(id)` | 短 id/完整 id → 完整 id；歧义返回空 |
| `canonical_id_for_item(item)` | 用资源实例查完整 id（最可靠） |
| `get_item(id)` | 完整/短 id 都能查；未知返回 null |
| `has_item(id)` | 是否存在 |
| `all_ids()` | 所有完整 id |
| `find_ammo_id_for_caliber(caliber)` | 返回弹药短 id（换弹逻辑沿用） |
| `get_all_items()` | 按显示名排序的全部物品 |
| `namespace_of(id)` / `base_id_of(id)` | 拆命名空间 |

其它内容类型（P10-B）：

| 方法 | 说明 |
|---|---|
| `register_content(kind, resource, base_id, p_namespace="core")` | 注册 enemies/maps/npcs/loot/equipment |
| `get_content(kind, id)` | 按类型查资源（完整/短 id） |
| `all_content(kind)` / `content_count(kind)` | 全部/数量 |
| `canonical_content_id(kind, id)` | 完整 id |
| `get_map` / `all_maps` | 地图（all_maps 按 min_level/名字排序） |
| `get_enemy` / `all_enemies` | 敌人 |
| `get_npc` / `all_npcs` | NPC（按 order/id 排序） |
| `get_loot_table` / `all_loot_tables` | 掉落表 |
| `get_equipment_layout` / `all_equipment_layouts` | 装备布局 |
| `get_skill` / `all_skills` / `skill_display_name` | 技能（data/skills 命名空间） |

（v1.19 起 `NpcDatabase` / `ItemDatabase` 门面已删除，全部用 `ContentRegistry.get_npc()` / `get_item()`。）

---

## 4. 存档格式

新存档里的物品：

```json
{
  "item_id": "core:pistol_m9",
  "count": 1,
  "weapon_state": {
	"loaded_ammo_id": "core:ammo_9x19"
  }
}
```

旧存档：

```json
{ "item_id": "pistol_m9", "count": 1 }
```

读取时 `ContentRegistry.get_item("pistol_m9")` 通过别名找到 `core:pistol_m9`。
下次保存会自动写成完整 id，旧档不需要手动迁移。

> 注意：新存档给旧版本游戏读会不认识 `core:` 前缀；这是单向兼容（新读旧可以，旧读新不行）。

---

## 5. 地图 / 敌人 / NPC / 掉落（P10-B）

扫描目录：

```
data/enemies    -> EnemyData      (core:melee_scav)
data/maps       -> MapData        (core:map_graybox)
data/npcs       -> NpcData        (core:quartermaster；entries 子目录忽略)
data/loot       -> LootTableData  (core:loot_scav_common)
data/equipment  -> EquipmentLayoutData
data/skills      -> SkillData
```

- 基地地图列表：`ContentRegistry.all_maps()`（不再直接扫 `data/maps`）
- 刷怪池：`MapData.enemy_roster_ids` 里写 `core:melee_scav` 等，`RaidSession` 用 `ContentRegistry.get_enemy(id)` 解析
- 旧字段 `MapData.enemy_roster` 仍兼容；新地图建议用 id
- NPC 直接走 `ContentRegistry.get_npc()` / `all_npcs()`，不再有独立门面
- 地图 id 在旧档 `Profile.unlocked_maps` 里仍是短 id（`map_graybox`）；v1.24 起基地解锁只看 `min_level`，`unlocked_maps` 仅保留兼容
- 掉落表 / 装备布局 / 技能的 `id` 不能为空，否则不会注册

地图 JSON/资源里不需要写完整 id；`.tres` 的 `id` 写短 id，命名空间由注册表加。

---

## 6. 冲突规则

- 完整 id 重复：`register_item` 拒绝并警告
- 短 id 重复（`core:pistol_m9` 和 `modid:pistol_m9`）：
  - 短 id 变成“歧义”，`get_item("pistol_m9")` 返回 null
  - 必须用完整 id 访问
  - 存档写物品时用资源实例的 `canonical_id_for_item`，不会猜错
- 核心内容目前没有冲突

---

## 7. 加新内容时要注意

- `.tres` 的 `id` 继续写短 id（`pistol_m9`），不要手动写 `core:pistol_m9`；命名空间由注册表加
- 不要改已发布物品的短 id（旧档引用它）
- 新 Mod 内容未来用 `register_item(item, "modid")`，条目里的 `item.id` 仍写短 id
- 物品在存档里由完整 id 标识；删除物品后旧档会报“未知 item_id”并丢弃该堆（P10-B 会改成占位物，不崩档）

---

## 8. 已验证

- 短 id / 完整 id 指向同一资源
- 新存档写入 `core:` 完整 id
- 旧短 id 通过 `_deserialize_stack` 读取
- 基地地图列表 = ContentRegistry.all_maps()
- MapData.enemy_roster_ids 全部能解析成 EnemyData
- 全部现有测试（集成 82 / 手感 16 / 敌人 24 / P9 21 / NPC 28）通过

---

## 9. 下一步（P11-A）

1. **P11-A**：ModLoader 扫描 `user://mods/*/mod.json`，加载数据型 Mod（散文件）
2. **P11-B**：`.pck` 挂载 + 依赖/顺序/冲突报告
3. **P12**：Mod 管理器 UI、未知 id 占位物、原子存档/备份、脚本型 Mod

详见 `docs/Mod 支持规划.md`。
