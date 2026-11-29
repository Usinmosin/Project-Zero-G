# ContentRegistry 与命名空间

`ContentRegistry` 是 Autoload，启动时扫描 `data/` 下所有内容资源，提供短 id/完整 id 查询和存档兼容。
`ItemDatabase` / `NpcDatabase` 旧门面已删除；**数据 Mod 已实现 P1**：`ModLoader` 扫描 `res://mods` + `user://mods`，按命名空间注册（见 [Mod 制作](开发参考/Mod 制作.md)）。

---

## 1. 命名空间

```text
core:pistol_m9      # 官方
modid:my_rifle      # 未来 Mod
pistol_m9           # 短 id 别名，旧存档/旧代码兼容
```

- `.tres` 的 `id` 继续写短 id，命名空间由注册表加。
- 新存档写完整 id；旧存档短 id 通过别名读取；旧读新不兼容（旧版本不认识 `core:`）。
- 不要改已发布物品的短 id。

## 2. 数据流

```text
data/items/*.tres, data/weapons/*.tres
  → ContentRegistry：full_id = "core:" + item.id；aliases[short] = full
  → SaveSystem：写 item_id = "core:pistol_m9"，读完整/短 id 都能解析
```

扫描目录：

| 目录 | 类型 | 示例 |
|---|---|---|
| `data/items/`（含 ammo/tools） | ItemData / AmmoData / GearData / ToolData | `core:pistol_m9` |
| `data/weapons/` | WeaponData | `core:rifle_ak` |
| `data/attachments/` | AttachmentData | `core:suppressor` |
| `data/body_modifications/` | BodyModifierData | `core:mut_iron_skin` |
| `data/enemies/` | EnemyData | `core:melee_scav` |
| `data/maps/` | MapData | `core:map_graybox` |
| `data/npcs/` | NpcData | `core:quartermaster` |
| `data/loot/` | LootTableData | `core:loot_scav_common` |
| `data/equipment/` | EquipmentLayoutData | — |
| `data/skills/` | SkillData | `core:medical` |

## 3. API

| 方法 | 说明 |
|---|---|
| `register_item(item, namespace="core")` | 注册物品，返回是否成功 |
| `register_alias(alias, full_id)` | 加别名 |
| `canonical_id(id)` | 短/完整 → 完整；歧义返回空 |
| `canonical_id_for_item(item)` | 用资源实例查完整 id（最可靠） |
| `get_item(id)` / `has_item(id)` | 查询；未知 null |
| `all_ids()` / `get_all_items()` | 全部 id / 按显示名排序 |
| `find_ammo_id_for_caliber(caliber)` | 换弹找弹（返回短 id） |
| `namespace_of(id)` / `base_id_of(id)` | 拆命名空间 |
| `register_content(kind, resource, base_id, namespace="core")` | 注册 enemies/maps/npcs/loot/equipment |
| `get_content(kind, id)` / `all_content(kind)` / `content_count(kind)` | 按类型查询 |
| `get_map` / `all_maps` | 地图（按 min_level/名字排序） |
| `get_enemy` / `all_enemies` | 敌人 |
| `get_npc` / `all_npcs` | NPC（按 order/id 排序） |
| `get_loot_table` / `all_loot_tables` | 掉落表 |
| `get_equipment_layout` / `all_equipment_layouts` | 装备布局 |
| `get_skill` / `all_skills` / `skill_display_name` | 技能 |

## 4. 冲突规则

- 完整 id 重复：拒绝并警告。
- 短 id 重复（`core:x` 与 `modid:x`）：短 id 变歧义，`get_item("x")` 返回 null；必须完整 id。
- 存档写物品时用 `canonical_id_for_item`，不猜短 id。

## 5. 加内容注意

1. `.tres` 的 `id` 写短 id，不写 `core:`。
2. id 唯一且发布后不改。
3. 新类型要同时改 `ContentRegistry` 的三张表、扫描目录、`register` 分支。
4. 删除物品后旧档会报未知 item_id 并丢弃该堆；以后可做占位物。
5. 地图解锁只看 `min_level`；`Profile.unlocked_maps` 仅兼容旧档。
6. `MapData.enemy_roster_ids` 推荐完整 id；旧 `enemy_roster` 字段仅兼容。

## 6. 测试

`ContentRegistry` 相关覆盖在 `item_runner`、`enemy_runner`、`npc_runner`、`integration`：短/完整 id、旧档别名、地图列表、敌人池解析。

## 7. 未来 Mod

数据 Mod 已实现：`ModLoader` + `ContentRegistry._scan_mods()` 扫描 `res://mods` / `user://mods`，物品完整 id 为 `modid:item_id`；限制与格式见 [Mod 制作](开发参考/Mod 制作.md)。
