# 物品与武器 TRES 制作

> 本文合并旧《如何添加武器和物品》与《武器数据与改装接口》。
> 新增物品/武器/装备/工具/配方时先看这里；配件另见《配件与2D图层》。

# 物品与武器 TRES 制作

本文档只讲“加内容”的操作流程。项目整体架构见 `# FPS 开发文档.md`，地图制作见 `docs/开发参考/地图制作指南.md`。

> 原则：**加物品、加武器、加敌人、加地图都不需要写代码**，只需要新建/修改 `.tres` 数据文件。
> 只有“全新行为”（比如会飞、会召唤）才需要加脚本。

---

## 0. 数据是怎么被读进来的

`ContentRegistry`（Autoload）在游戏启动时递归扫描两个目录：

```
res://data/items/     -> ItemData / AmmoData / GearData
res://data/weapons/   -> WeaponData（以及 data/weapons/frames 下的 SpriteFrames）
```

- 每个 `.tres` 都会注册为 `{id: 资源}`；**id 必须唯一且不能为空**
- 存档只存 `item_id`，读档时用 id 查回资源。所以 **id 一旦发布就不要改**（改了旧档会变成“未知物品”）
- 新存档写完整 id（`core:pistol_m9`），旧存档的短 id（`pistol_m9`）通过别名继续可读；`.tres` 里仍然写短 id
- 新增/修改 `.tres` 后重启游戏（编辑器里也可以先 `Ctrl+S` 保存再运行）

物品类型（`ItemData.item_type`）：

| 值 | 类型 | 说明 |
|---|---|---|
| 0 | MATERIAL | 材料 |
| 1 | AMMO | 弹药（用 AmmoData） |
| 2 | MEDICAL | 医疗 |
| 3 | LOOT | 战利品 |
| 4 | WEAPON | 武器（用 WeaponData） |
| 5 | GEAR | 可穿戴装备（用 GearData） |

---

## 1. 添加一个普通物品

以医疗包为例：

1. 在文件系统面板右键 `data/items` → **新建 → 资源**
2. 搜索并选择 `ItemData`，保存为 `data/items/bandage.tres`
3. 在 Inspector 填：

| 字段 | 示例 | 说明 |
|---|---|---|
| `id` | `bandage` | 唯一 id，小写+下划线，**不要改** |
| `display_name` | `绷带` | 界面显示名 |
| `description` | `止血用` | 可选 |
| `icon` | 可选 | 2D 图标，目前 UI 没用到 |
| `volume` | `0.5` | 占背包容积 |
| `weight` | `0.1` | 重量（kg） |
| `max_stack` | `5` | 最大堆叠；武器必须是 1 |
| `base_value` | `30` | 估值（撤离津贴/商店买卖价都按它算） |
| `item_type` | `MEDICAL` | 物品类型 |
| `caliber` | 空 | 只有弹药/武器用 |

保存后重启，`ContentRegistry` 会打印已加载数量 +1。

---

## 2. 添加一种弹药 / 新口径

1. 新建资源 → `AmmoData`，保存到 `data/items/`
2. 填 `id`（如 `ammo_556`）、`display_name`、`volume`、`weight`、`max_stack`
3. **`caliber` 必须和武器的 `caliber` 完全一致**（如 `5.56`）
4. `damage`（单发伤害）、`projectile_speed`（弹速）、`gravity`（下坠）决定子弹手感

换弹时 `WeaponController` 会调用 `ContentRegistry.find_ammo_id_for_caliber(武器.caliber)` 自动找对应弹药，**不需要改代码**。
如果同一口径有多个弹药，会取扫描到的第一个；需要“多种弹种”时再扩展优先规则。

---

## 3. 添加一件可穿戴装备

1. 新建资源 → `GearData`，保存到 `data/items/`
2. 填基础字段 +：
   - `gear_slot`：必须是某个装备槽的 `gear_slot`，当前有 `armor`（身体）/ `helmet`（头）/ `hands`（手）/ `legs`（腿）/ `rig`（弹挂）
   - `armor_value`：该装备基础护甲值，按覆盖部位生效
   - `armor_profile`（可选）：按部位指定护甲值，如 `{"head": 10, "thorax": 30}`
   - `extra_capacity`：预留，弹挂扩容用
   - `covered_slots`：**只有 body/armor 装备生效**，可选 `["head","hands","legs"]`；覆盖后对应槽锁定。手/腿等装备填了也会被忽略。
3. 如果要做**新槽位**（例如 `cyberware`）：
   - 打开 `data/equipment/player_layout.tres` / `humanoid_layout.tres`
   - 新增一个 `EquipmentSlotData`：`id`、`display_name`、`kind = GEAR`、`gear_slot`、`order`
   - 基地装备栏会自动多出这个槽，不用改 UI 代码

---

## 4. 添加一把武器

### 4.1 新建 WeaponData

> 推荐：复制 `data/templates/weapon_template.tres` 到 `data/weapons/` 再改，模板已包含后坐力/人机功效/改装接口字段。
> 完整说明见 `docs/开发参考/物品与武器TRES.md`。

1. 新建资源 → `WeaponData`，保存到 `data/weapons/`（如 `smg.tres`）
2. 基础字段：

| 字段 | 示例 | 说明 |
|---|---|---|
| `id` | `smg_mp5` | 唯一 id |
| `display_name` | `MP5` | 显示名 |
| `volume` / `weight` / `base_value` | 5 / 2.5 / 400 | 背包与估值 |
| `max_stack` | **1** | 武器不能堆叠 |
| `item_type` | `WEAPON` | 必须 |
| `caliber` | `9x19` | 对应 AmmoData.caliber（口径用实际弹种：9x19 / 7.62x39 / 7.62x51 / 12ga） |
| `weapon_class` | `LONG` / `SHORT` / `MELEE` | 0/1 长枪；2 手枪（标签带 pistol/手枪）；3 近战（MELEE） |
| `fire_rate` | `0.1` | 两发之间的冷却（秒）；越小射速越快 |
| `auto_fire` | `true` | 按住左键连发 |
| `max_ammo` | `30` | 弹匣容量；近战填 0 |
| `has_special_fire_mode` | `false` | 是否允许 B 切换特殊射击模式 |
| `can_toggle_single_auto` | `false` | 允许 单发 ↔ 连发 |
| `can_toggle_single_double` | `false` | 允许 单发 ↔ 双击发（双管） |
| `reload_time` | `2.0` | 换弹时间（**动画会按这个时长自动缩放**） |
| `pellets_per_shot` | `1` | 霰弹枪 >1 |
| `spread_angle` | `0.0` | 散布角度（度），0 = 绝对精准 |
| `melee_damage` | `30` | 仅近战：基础伤害（受近战技能加成） |
| `melee_range` | `2.4` | 仅近战：攻击距离（米） |
| `melee_arc_deg` | `90` | 仅近战：扇形角度 |
| `max_durability` | `1000` | 耐久上限 |
| `durability_loss_per_shot` | `5.0` | 每发掉耐久（按武器配置） |
| `projectile_scene` | `res://scenes/entities/projectile.tscn` | 子弹场景，通常不用换 |
| `sprite_frames` | 你的 SpriteFrames | 2D 武器动画 |
| `shoot_sound` | `res://audio/sfx/pistol_shot.mp3` | 开火音效 |
| `reload_sound` | `res://audio/sfx/reload_rifle.wav` | 换弹音效 |
| `bolt_sound` | `res://audio/sfx/bolt_action.mp3` | 拉栓音效 |
| `bolt_action` | `false` | 是否栓动武器（开火后播拉栓） |
| `tint_color` | 白色 | 2D 武器染色 |

3. “后坐力”分组（详见开发文档 5.10.3）：

| 字段 | 示例 | 说明 |
|---|---|---|
| `recoil_pitch` | `1.5` | 单发上抬（度） |
| `recoil_yaw` | `0.5` | 单发左右随机（±度） |
| `recoil_max_pitch` | `14` | 连射累计上限（度） |
| `recoil_recovery` | `5` | 回正速度 |
| `recoil_view_kick` | `5` | 2D 武器视觉上顶（像素） |
| `ergonomics` | `50` | 人机功效 0~100；越高后坐/摆动越小、回正越快 |
| `tags` | `["pistol"]` | 武器基础标签；与技能 id 同名；手枪槽要求 `pistol`/`手枪` |
| `two_stage_reload` | `false` | 两段式换弹（单管霰弹枪等） |

> 快捷键不写进武器 `.tres`：每把武器的 `WeaponState.hotkey` 由玩家在 Tab 界面设置（1~0），随武器存档。
> 近战武器做 0 弹药、`weapon_class=MELEE`、`tags=["melee"]`，并填 `melee_damage/range/arc`；详见 `docs/开发参考/武器快捷键与近战.md`。

4. “改装接口”分组：

| 字段 | 示例 | 说明 |
|---|---|---|
| `modding_enabled` | `true` | 整把武器是否开放改装 |
| `mod_slots` | 数组 | 每个 `WeaponModSlotData` 有 `enabled` 开关 |

> 手枪当前开放枪口/枪托/连发组件；AK 开放枪口/瞄具/握把；弹匣、枪托等可逐个锁定。
> 配件（AttachmentData）放 `data/attachments/`，安装/卸载见 `docs/开发参考/配件与2D图层.md`。
> 标签、标签技能、空仓/战术/两段式换弹动画详见 `docs/开发参考/武器标签、技能与换弹动画.md`。

> 伤害不在武器上，而在**弹药**的 `damage` 里。换弹种 = 换伤害/弹速/下坠。

### 4.2 武器动画（SpriteFrames）

1. 新建资源 → `SpriteFrames`，保存到 `data/weapons/frames/`
2. 必须包含**三个动画名**：`idle`、`fire`、`reload`（名字不能改）
3. 把序列帧拖进对应动画，设置 FPS
4. 把 SpriteFrames 拖到 WeaponData 的 `sprite_frames`

动画播放规则（v1.9 已实现）：
- **开火**：每次开火都从 `fire` 的第 0 帧重新播放，哪怕上一枪还没播完（高射速武器不会“卡在动画中间”）
- **换弹**：动画播放速度自动缩放为 `动画总时长 / reload_time`，保证动画结束点 = 换弹结束点
  - 动画比换弹长：加速（上限 5 倍）
  - 动画比换弹短：放慢（下限 0.2 倍）
  - 所以做新枪时只要填合理的 `reload_time`，不用逐把手工调 FPS
- `idle` 是默认待机动画；切换武器时会自动回到 idle

### 4.3 让新武器能被拿到

任选：

1. **放进基地仓库/起始装备**：修改 `GameState._create_default_profile()`（代码）或直接改存档 JSON；更推荐做一份 `data/equipment/...` 的初始配置（未来会数据化）
2. **给敌人装备**：打开 `data/enemies/*.tres`，把武器拖到 `primary_weapon`（长枪）或 `sidearm`（短枪）
3. **放进掉落表**：见第 6 节
4. **F1 调试面板**：`debug_panel.gd` 目前硬编码了几个按钮，可以照抄一行 `_give_item("smg_mp5", 1)`（开发期临时手段）
5. **NPC 商人**：在 `data/npcs/entries/` 新建 `NpcShopEntryData`，拖进对应 `NpcData.shop_entries`；不会自动上架，需要手动配货架（见 docs/开发参考/NPC商人与好感度.md）

---

## 5. 敌人、掉落表、地图

- **敌人**：见开发文档 5.13，复制 `data/enemies/*.tres` 改数值/装备/颜色
- **掉落表**：见第 6 节
- **地图**：见 `docs/开发参考/地图制作指南.md`

---

## 6. 掉落表怎么配

1. 新建 `LootTableData`，保存到 `data/loot/`
2. 设置 `min_rolls` / `max_rolls`（抽几次）
3. 在 `entries` 里添加 `LootEntryData`：
   - `item`：物品资源
   - `weight`：相对权重（越大越容易出）
   - `min_count` / `max_count`：数量范围
4. `guaranteed` 里放“必掉”条目（每次结算都会给）
5. 把 LootTable 拖到 `EnemyData.loot_table`
6. 敌人死亡时会调用 `LootService.roll()`，结果追加到尸体携带物，可在搜刮界面看到

> 同一个条目重复放多次 = 提高权重；掉落表是纯数据，箱子/任务奖励以后也可以复用。

---

## 7. 测试清单

新增内容后建议按顺序检查：

1. 启动游戏，看控制台有没有 `ContentRegistry: 完整 id 重复` / `物品缺少 id` / `SaveSystem: 未知 item_id` 警告
2. F5 进基地，确认仓库/装备栏/武器槽能看到新物品
3. 拿新武器实战：开火（fire 从第一帧重播）、打空（按 reload_time 播完换弹动画）、命中（伤害来自弹药）
4. 口径：新武器 `caliber` 要和某份 AmmoData 的 `caliber` 一致，否则换弹会提示“未知口径”
5. 武器槽：`weapon_class = LONG` 只能进 0/1 槽；2 槽要标签 `pistol`/`手枪`；3 槽要 `MELEE`/`melee` 标签
6. 掉落：击杀带该 LootTable 的敌人，检查尸体物品

---

## 8. 常见坑

| 现象 | 原因 / 解决 |
|---|---|
| 启动没有新物品 | 没放在 `data/items` 或 `data/weapons` 下；或 id 为空 |
| 控制台 `id 重复` | 两个 .tres 用了同一个 id，改一个 |
| 读档后物品变“未知物品” | 改了物品 id，或删了 .tres；存档只认 id |
| 武器装不进槽 | 0/1 槽要 LONG；2 槽要 `pistol`/`手枪` 标签；3 槽要 MELEE/`melee` |
| 换弹没反应/提示未知口径 | 武器的 `caliber` 没有对应 AmmoData |
| 开火没子弹/报错 | `projectile_scene` 为空；照抄 `res://scenes/entities/projectile.tscn` |
| 换弹动画不缩放/没动画 | SpriteFrames 里没有名为 `reload` 的动画；必须有 `idle/fire/reload` |
| 开火动画卡住 | 现在每次开火都会重播；如果还卡，检查 `fire` 动画是否只有 1 帧或 FPS 为 0 |
| 掉落表报类型错误 | entries 必须是 `Array[LootEntryData]`；每条的 `item` 不能为空 |
| 敌人不刷/刷太多 | 检查地图里 `enemy_spawn` 组的 Marker3D 数量、MapData.enemy_count_range 和 roster |

---

## 9. 与 Mod 的关系

现在的流程 = 官方内容的流程：
- 新增物品/武器/敌人/地图都是“新建 .tres + 放在标准目录”
- Mod 支持（规划中）会把这套流程扩展到 `user://mods/` 的内容包，并加 id 命名空间、加载顺序、校验。
  详见 `docs/Mod 支持规划.md`。

---

## 附录：武器数据与改装接口

本文档讲武器静态数据（后坐力 / 重量 / 人机功效）、带开关的改装接口、以及敌人与玩家共用枪声。

---

## 1. 武器数据模板

复制 `data/templates/weapon_template.tres` 到 `data/weapons/`，改 id / 名字 / 模型 / 音效即可。
模板不在 ContentRegistry 的扫描目录里，不会变成游戏物品。

`WeaponData`（extends ItemData）字段：

| 字段 | 说明 |
|---|---|
| `id` / `display_name` / `description` | 物品基础 |
| `volume` / `weight` / `base_value` | 背包体积 / 重量 / 价值 |
| `weapon_class` | 0 长枪 / 1 短枪 / 2 近战 |
| `fire_rate` | 两发间隔（秒） |
| `max_ammo` / `reload_time` | 弹匣 / 换弹 |
| `auto_fire` | 全自动 |
| `pellets_per_shot` / `spread_angle` | 弹丸数 / 散布 |
| `projectile_scene` / `sprite_frames` / `shoot_sound` | 子弹 / 动画 / 枪声 |
| `reload_sound` / `bolt_sound` / `bolt_action` | 换弹声 / 拉栓声 / 是否栓动 |
| `max_durability` / `durability_loss_per_shot` | 耐久 |
| `recoil_pitch` / `recoil_yaw` / `recoil_max_pitch` | 后坐力 |
| `recoil_recovery` / `recoil_view_kick` | 回正 / 视觉后坐 |
| `ergonomics` | 人机功效 0~100 |
| `tags` | 武器基础标签（改装标签来自配件，见 `docs/开发参考/配件与2D图层.md`） |
| `mod_tag_exp_multiplier` / `skill_exp_per_shot` | 改装标签经验系数 / 每发基础经验 |
| `modding_enabled` | 整把武器是否开放改装 |
| `mod_slots` | 改装接口数组（见下） |
| `two_stage_reload` / `reload_stage_split` | 两段式换弹 / 第一段时长比例 |

---

## 2. 人机功效 / 重量 / 后坐力

参考塔科夫的三项：

- **后坐力**：`recoil_*`，相机后坐由 `RecoilComponent` 应用
- **重量**：继承 `ItemData.weight`，影响背包负重（未来可影响移速）
- **人机功效**：`ergonomics` 0~100，越高：
  - 后坐力上下抬更小（`RecoilComponent` 里 `handling` 系数）
  - 后坐回正更快
  - 2D 武器 move bob / look sway 更小（`WeaponSway.set_ergonomics`）
- 当前数值：
  - 手枪：ergonomics 78
  - AK-47：ergonomics 45

> 重量目前只参与背包负重和详情展示，还没有直接降低移动速度。

---

## 3. 改装接口

每个武器都有 `mod_slots`，但每个接口有独立的 `enabled` 布尔值：

```gdscript
class_name WeaponModSlotData
@export var id: String                 # muzzle / optic / grip / magazine / stock
@export var display_name: String
@export var enabled: bool = false      # 这个接口是否开放
@export var allowed_tags: Array[String]
@export_multiline var description: String
```

两层开关：

1. `WeaponData.modding_enabled`：整把武器是否允许改装
2. `WeaponModSlotData.enabled`：具体接口是否开放

只有 `modding_enabled = true` 且 `slot.enabled = true`，接口才算可用。
`WeaponData` 提供：

- `is_modding_available()`
- `get_enabled_mod_slots()`
- `has_mod_slot(slot_id)`

当前配置：

| 武器 | 开放接口 | 锁定接口 |
|---|---|---|
| 手枪 | 枪口、枪托、连发组件 | 弹匣、瞄具 |
| AK-47 | 枪口、瞄具、握把 | 弹匣、枪托 |

### 怎么改

打开 `data/weapons/pistol.tres` / `rifle.tres`：

- `modding_enabled = false` → 整把枪关闭改装
- 每个 `mod_slots` 子资源的 `enabled` 控制单个接口
- `allowed_tags` 留给未来附件筛选（例如消音器 `suppressor`）
- 新接口：加一个 `WeaponModSlotData` 子资源，填 id/名字/标签

> 这一版只做**数据接口 + 详情展示**，还没有“附件物品、安装/拆卸 UI、属性加成”。后续做改装系统时直接读这些字段即可。

---

## 4. 敌人与玩家共用枪声

玩家开火：`WeaponController/ShootPlayer`（AudioStreamPlayer，2D）
敌人开火：`Enemy/ShootSound`（AudioStreamPlayer3D，空间音源）

两者都读同一个 `WeaponData.shoot_sound`：

```gdscript
_shoot_player.stream = wd.shoot_sound
_shoot_player.play()
```

所以远程敌人拿 AK 时和玩家拿 AK 的枪声是同一个音频文件，只是敌人是 3D 定位、有距离衰减。

---

## 5. 加一把新武器

1. 复制 `data/templates/weapon_template.tres` → `data/weapons/my_gun.tres`
2. 填 id、显示名、重量、口径、弹匣、射速、换弹、后坐力、人机功效
3. 拖 `SpriteFrames`（idle/fire/reload）、`shoot_sound`、`projectile_scene`
4. 决定 `modding_enabled` 和每个 `mod_slots.enabled`
5. 让玩家拿到：NPC 货架 / 掉落表 / 初始装备
6. 重启游戏，在物品详情里检查数值和改装接口

---

## 6. 相关文件

- `scripts/data/weapon_data.gd`
- `scripts/data/weapon_mod_slot_data.gd`
- `data/templates/weapon_template.tres`
- `scripts/entities/recoil_component.gd`
- `scripts/entities/weapon_sway.gd`
- `scripts/entities/enemy.gd`（`_play_shoot_sound`）
- `scenes/entities/enemy.tscn`（ShootSound 3D 音源）

---

## 7. 已验证

- 手枪人机功效 78、只开放枪口
- AK-47 人机功效 45、开放枪口/瞄具/握把，弹匣/枪托锁定
- 远程敌人开火时 `ShootSound.stream == WeaponData.shoot_sound`
- 后坐力/摆动测试仍然通过（ergonomics 已参与计算）

---

## 8. 已知限制

- 改装只有数据/展示，没有附件物品、安装 UI、属性加成
- 重量还没有影响移速
- 人机功效只作用于后坐回正和 2D 摆动，不影响开镜（没有 ADS）
- 枪声是同一个音频文件；未来可以按武器换不同枪声，填 `shoot_sound` 即可
