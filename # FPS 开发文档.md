# Project: Zero-G · 开发文档 v1.64（精简版）

最后更新：2026-11-14  
项目路径：`D:\doomlike\Project Zero-G`  
引擎：Godot 4.7.2（Forward+ / Jolt / Windows）

用途：本文档是当前项目的唯一快速接手参考。已压缩旧版按版本堆叠的变更记录，只保留**当前真实架构、系统、数据、测试、坑和下一步**。详细单系统说明见 `docs/`。

---

## 1. 快速接手

### 1.1 项目定位

3D 第一人称搜打撤（Extraction Shooter）：

```text
主菜单 → 基地整备 → 进入地图 → 战斗/搜刮 → 撤离点带出
                                      └→ 死亡按配置丢失携带物
```

核心原则：

- 数据与逻辑分离
- 场景与服务分离
- 事件驱动解耦
- 组件化，给未来升级留接口
- 每个阶段结束必须可运行

### 1.2 当前可玩闭环

- 基地：仓库、背包、4 武器槽、头/身体/手/腿/弹挂装备、商人、改枪、医疗终端、地图选择、出击
- 局内：射击/换弹/近战、敌人 AI、搜刮、尸体/掉落物互动、Tab 装备背包、身体改造查看、撤离
- 结算：成功撤离写回仓库/装备/技能/资金；死亡按 `death_drop_mode`
- 存档：3 个栏位，自动备份 `.bak`

### 1.3 关键路径

| 用途 | 路径 |
|---|---|
| 主场景 | `scenes/main.tscn` |
| 主菜单 | `scenes/ui/main_menu.tscn` |
| 基地 | `scenes/base.tscn` |
| Raid 场景 | `scenes/main.tscn` + 地图场景（地图场景由 SceneManager 载入） |
| 玩家 | `scenes/entities/player.tscn` |
| 敌人 | `scenes/entities/enemy.tscn` |
| 导出 preset | `Project-Zero-G` → `../Project-Zero-G.exe` |
| 正式 user 数据 | `%APPDATA%\Godot\app_userdata\Project- Zero-G` |

### 1.4 Autoload 顺序（不可随意改）

```text
1 EventBus
2 GameLog          ← 技能/系统日志
3 Settings
4 SaveSystem
5 ContentRegistry   ← 扫描物品/武器/敌人/地图/NPC/掉落/装备/技能/身体改造
6 GameState         ← 依赖 SaveSystem + ContentRegistry
7 SceneManager
8 MusicManager
9 CombatDirector
10 Economy
11 ItemUI
12 UiState
```

`LootService` / `GunfireService` / `AttachmentService` 是 `class_name` 静态服务，不是 Autoload。

### 1.5 测试

36 个套件，768 项，全部通过。详见第 8 节。

---

## 2. 当前完成状态

| 模块 | 状态 | 说明 |
|---|---|---|
| 移动/射击/换弹 | ✅ | 摄像机、后坐力、武器摆动、弹道、弹匣/备弹 |
| 武器槽 | ✅ | 4 槽：0/1 长枪、2 手枪、3 近战；1~0 可配置 |
| 武器改装 | ✅ | 接口数据、属性修正、标签、配件 2D 图层 |
| 生命系统 | ✅ | 7 部位、黑肢惩罚、手术包、头/胸致死、按部位护甲 |
| 装备覆盖 | ✅ | 头/身体/手/腿/弹挂；body 可覆盖并锁定其他槽 |
| 身体改造 | ✅ | 数据、存档、生命修正、医疗终端安装/卸下、技能限制 |
| 制造/改枪 | ✅ | 基地制造台、基地改枪台、工作台限制布尔值；通用配方数据 |
| 敌人 | ✅ | 近战/手枪/步枪 AI，感知、巡逻、搜索、装备、掉落、战术角色、AI 导演补人、7 部位命中盒 |
| 搜刮/互动 | ✅ | E 提示、多目标滚轮选择、尸体/掉落物 |
| 基地 | ✅ | 仓库/背包/装备/商人/改枪/地图/存档 |
| 角色档案 | ✅ | 基地等级+技能+身体改造；局内只看身体改造 |
| 地图 | ✅ | GridMap 调色板、模板、导航、刷怪点、撤离 |
| 经济/NPC | ✅ | 商人物品/好感度、价格、撤离津贴 |
| 音乐/音效 | ✅ | 基地/菜单/战斗音乐、交叉淡化、循环修复 |
| 存档 | ✅ | 3 栏位、备份、技能/装备/身体改造 |
| 自动化测试 | ✅ | 36 套件，768 项 |

---

## 3. 目录结构

```text
D:\doomlike\Project Zero-G\
├── project.godot
├── export_presets.cfg
├── # FPS 开发文档.md
├── docs/                       # 单系统详细文档
├── scenes/
│   ├── main.tscn / base.tscn
│   ├── entities/               # player / enemy / pickup / projectile
│   ├── maps/                   # map_1 / map_2 / map_template
│   ├── map_kit/                # GridMap 调色板
│   └── ui/                     # HUD / inventory / menus / gear_slot
├── scripts/
│   ├── base/                   # 基地 UI
│   ├── data/                   # 数据类
│   ├── entities/               # 玩家/敌人/武器视图
│   ├── map/                    # 地图/刷怪
│   ├── raid/                   # Raid 流程、装备、技能
│   ├── services/               # Autoload/静态服务
│   └── ui/                     # HUD/面板
├── data/
│   ├── items/ weapons/ attachments/
│   ├── body_modifications/     # 身体变异/器官
│   ├── equipment/              # 装备布局
│   ├── enemies/ maps/ npcs/ loot/ skills/ music/ economy/
├── audio/                      # SFX / BGM
├── sprites/                    # 武器/图标美术
├── addons/
└── tools/                      # 编辑器辅助/验证
```

测试副本在仓库外：`C:\Users\Pagliacci\Documents\deepseek-harness\default-workspace\_testbed`，测试脚本在 `_tools/`。

---

## 4. 架构

### 4.1 三层分离

```text
数据层：Resource（ItemData / WeaponData / EnemyData / MapData / …）
逻辑层：Node / Service（Player / Enemy / WeaponController / HealthComponent / …）
表现层：Scene / UI（player.tscn / enemy.tscn / HUD / InventoryPanel / …）
```

### 4.2 Profile 是唯一持久真相

`Profile` 存：

- `stash` / `backpack`
- `equipped_weapons`（固定 4 格，可 null）
- `equipment`（槽位 id → ItemStack）
- `skills`
- `body_modifications`（已安装身体变异/器官 id）
- `npc_affinity` / `unlocked_maps` / `currency`
- `death_drop_mode` / `stats`

Raid 中不直接改 Profile；撤离/死亡结算时由 `GameState.sync_from_world()` 写回。

### 4.3 Raid 事务模型

```text
出击：Profile 快照 → Raid 场景
局内：操作世界/玩家组件
撤离：写入战利品、装备、技能、资金 → 保存 → 回基地
死亡：按 death_drop_mode 处理
```

### 4.4 事件与信号

- 跨场景：`EventBus`（命中、击杀、噪声、技能经验、战斗状态等）
- 场景内：Node 信号（UI、装备变化、血量变化）
- `UiState`：Raid 内界面栈，统一 Tab/Esc/F1、暂停、鼠标模式

### 4.5 物品模型

所有可拾取物统一 `ItemStack`：

```text
ItemStack = item + count + weapon_state
```

`WeaponState` 随武器保存：

- `magazine_ammo`
- `loaded_ammo_id`
- `current_durability`
- `reload_stage`
- `installed_attachments`
- `hotkey`

---

## 5. 系统

### 5.1 输入与 UI 层级

| 输入 | 行为 |
|---|---|
| WASD / Space | 移动 / 跳跃 |
| 左键 | 射击 / 近战 |
| R | 换弹 |
| G | 丢弃/放置（按上下文） |
| E | 互动/搜刮 |
| Tab | 局内装备背包；角色档案内返回上一级 |
| Esc | 关闭最上层；无界面时暂停菜单 |
| 1~0 | 武器快捷键（可配置） |
| F1 | 调试面板 |

Raid 界面由 `UiState` 管理：

- 有界面：暂停 + 鼠标可见
- 无界面：继续 + 鼠标捕获
- 结算界面出现后不再响应 Tab/Esc/F1

角色档案：

- 基地：总览/技能/身体改造，Tab 子页→总览，总览→关闭，Esc 关闭
- 局内：只能看身体改造，不显示等级/技能；Tab 关闭回 Tab 面板，Esc 关闭整个 Tab

### 5.2 背包 / 武器 / 弹药

- 背包双限制：容积 + 负重
- 武器槽 4 个：0/1 长枪、2 手枪、3 近战
- 武器 hotkey 存在 `WeaponState.hotkey`，同一键互斥
- 弹匣与备弹分离：`magazine_ammo` + 同口径备弹
- HUD 显示武器图标、弹匣/备弹；近战显示“近战”

### 5.3 武器改装

- `WeaponData.modding_enabled` + `mod_slots`
- `WeaponModSlotData`：接口 id、显示名、`enabled`、`allowed_tags`
- `AttachmentData`：槽、标签、属性修正、`visuals`
- 安装/卸下由 `AttachmentService` 统一处理
- 配件 2D 图层：
  - `AttachmentVisualData`：`frames` / `texture` / offset / scale / z / behind / hide_on_animations
  - `WeaponView` 支持多个 `AnimatedSprite2D` / `Sprite2D` 层
  - 没有 frames/texture 的配件不显示，底枪保持原样
  - 3 个以上配件只是多层，不需要画组合图

> 武器改装是独立系统，不在角色档案的“身体改造”页里。

### 5.4 生命 / 护甲 / 部位

7 部位：

```text
head / thorax / stomach / left_arm / right_arm / left_leg / right_leg
```

规则：

- 总生命 = 各部位最大生命之和
- 头 / 胸归零 → 死亡
- 其他部位归零 → 黑肢
- 黑肢继续受伤，按比例转到胸
- 黑肢会实际惩罚移动/跳跃/散布/换弹/后坐
- 普通医疗品治疗未黑肢部位；黑肢需要手术包
- HUD 显示总血条 + 7 部位行

黑肢惩罚：

| 状态 | 移动 | 跳跃 | 散布 | 换弹 | 后坐 |
|---|---|---|---|---|---|
| 单腿 | 0.65 | 0.80 | — | — | — |
| 双腿 | 0.40 | 0.50 | — | — | — |
| 单手 | — | — | 1.35 | 1.25 | 1.15 |
| 双手 | — | — | 1.80 | 1.60 | 1.35 |

手术包 `surgery_kit` 使用 `ConsumableData.restore_blacked_parts`，修复一个黑肢到最大生命 35%；头/胸不可手术（归零即死）。

护甲按部位：

| 装备槽 | 覆盖 |
|---|---|
| `helmet` | 头 |
| `armor` | 胸、腹 |
| `hands` | 左右手 |
| `legs` | 左右腿 |

- `GearData.armor_value` / `armor_profile` 按部位减伤
- 减伤：`armor / (armor + 50)`，上限 75%
- body 装备可用 `covered_slots` 覆盖 `head/hands/legs`，锁定对应槽
- 非 body 装备的 `covered_slots` 被忽略
- 覆盖槽在基地/局内 UI 显示，不能穿装备

人形敌人全部挂 `HealthComponent`，`Enemy.take_damage()` 走部位系统；`EnemyData` 支持 `armor_item` / `helmet_item` / `hands_item` / `legs_item` / `rig_item`。

### 5.5 身体变异 / 器官改造

数据：`BodyModifierData extends ItemData`

```text
id / display_name / description / icon / volume / weight / base_value
category: MUTATION / ORGAN / CYBERWARE
part_id / health_bonus / damage_multiplier / tags

install_station = "medical_terminal"
requires_medical_terminal = true
required_skill_id = "medical"
required_skill_level
required_items: Array[CraftIngredientData]
```

- 内容目录：`data/body_modifications/`，同时注册为物品（`item_type = BODY_MOD`）
- 未安装时是普通仓库物品
- 安装消耗 1 个本体 + `required_items`
- 已安装 id：`Profile.body_modifications`
- 卸下把本体退回仓库
- 基地“医疗终端”：检查医疗等级/本体/材料，安装/卸下
- `requires_medical_terminal=false`：战局背包右键“安装身体改造”，消耗背包材料，立即应用生命修正
- `requires_medical_terminal=true`：战局内拒绝，提示去基地医疗终端
- 角色档案：基地看已安装/可用；局内 Tab 只看身体改造，不显示等级/技能
- Player 进入场景时把已安装数据写入 `HealthComponent.body_modifiers`
- 示例：`mut_iron_skin`（医疗1、绷带2）、`organ_second_heart`（医疗3、急救针2）
- 医疗经验来源：局内使用医疗品（每次 20）

安装/卸下、战地安装、制造台、改枪台均已实现。

### 5.6 互动 / 搜刮

- 准星附近扫描尸体/掉落物（球形查询 + World 射线遮挡）
- 单目标显示 `按 E 互动：...`
- 多目标显示列表，滚轮切换，E 与选中项互动
- `PickupItem` / `Enemy` 实现 `get_interact_label()` / `get_interact_position()`
- 尸体只有 `is_dead()` 才可搜刮
- 搜刮窗口支持拿取装备/武器/携带物

### 5.7 敌人 / AI / 刷怪 / 掉落

- 敌人场景统一 `enemy.tscn`，`EnemyData` 区分行为/外观/装备/掉落
- 状态机：巡逻、警戒、追击、攻击、搜索、死亡
- 感知：视锥、遮挡、听觉（枪声/脚步）
- 导航：`NavigationAgent3D`
- 刷怪：地图 `enemy_spawn` Marker3D + `MapData.enemy_roster` / 等级
- 掉落：`LootService` + `LootTableData`，武器必掉，护甲按概率
- 尸体保留装备栏，可逐件搜刮

### 5.8 地图

- GridMap 调色板 + MeshLibrary
- `map_template.tscn` 复制
- 导航烘焙、玩家出生、敌人巡逻点、撤离点
- `MapData`：地图 id/显示名/场景/等级/敌人池/音乐
- 地图解锁只看等级要求
- 导出必须 `all_resources`，动态资源 `.remap` 已处理

详见 `docs/地图制作指南.md`、`docs/导出地图与资源.md`。

### 5.9 基地 / 经济 / NPC

- 基地：仓库无上限、背包限容积/负重、装备栏、武器槽
- 商人：军需官/医疗官，货架数据、好感度、买卖
- 经济：`Economy` 静态价格、卖出比例、撤离津贴
- 存档：手动/出击/退出写盘，`.bak` 备份

### 5.10 音乐 / 音效

- `MusicManager`：菜单/基地/关卡/战斗音乐，双音源交叉淡化
- 音乐分组 `DEFAULT/LEVEL`，关卡音乐开关
- WAV 循环用 `get_length() * mix_rate` 计算真实帧数
- 音效：枪声、换弹、拉栓、弹壳、脚步、子弹呼啸、受伤

### 5.11 基地设施 / 工作台 / 工具

基地顶栏避免溢出，改为：

```text
标题 | 等级/统计/资金 | 设施 | 存档 | 设置 | 主菜单
```

“设施”菜单：

- 角色
- 医疗终端
- 工作台
- 商人
- 音乐

旧商人按钮隐藏。

#### 工作台

制造台 + 改枪台合并为“工作台”，两个分支：

- 改装
- 制造

工具：

```gdscript
ToolData.tool_type = CRAFTING / GUNSMITHING / MEDICAL
```

- 工作台有两个工具槽：制造工具、改枪工具
- 医疗终端有一个医疗工具槽
- 工具不消耗，安装后保留；卸下退回仓库
- 没有工具时对应分支不可用

Profile：

```gdscript
workbench_tools = {"crafting": tool_id, "gunsmithing": tool_id}
medical_tool = tool_id
```

制造：

- 读取 `ItemData.craft_recipe`
- 技能等级 / 配方是否学会 / 材料检查
- 消耗材料，产物进仓库
- 示例：手术包 = 医疗2 + 绷带2 + 急救针1

改装：

- 选择装备槽/仓库/背包武器
- 按接口安装/卸下配件
- 可处理 `requires_workbench=true`

医疗终端：

- 需要医疗工具
- 检查医疗等级 / 本体 / 材料
- 安装/卸下，写 `Profile.body_modifications`
- `requires_medical_terminal=false` 可在战局背包右键安装
- 角色档案身体改造页有“打开医疗终端”快捷按钮

武器配件：

```gdscript
AttachmentData.requires_workbench: bool
```

- true：只能基地工作台装卸，战局内拒绝
- false：战局内可装卸
- 当前枪托/连发组件为 true，消音器/红点/前握把为 false

制造/改枪通用数据：

```text
CraftIngredientData：item_id / count
CraftRecipeData：required_skill_id / required_skill_level /
  requires_known_recipe / ingredients
```

- 物品通过 `ItemData.craft_recipe` 挂配方
- `requires_known_recipe=false`：技能达到自动学会
- `requires_known_recipe=true`：需 `Profile.known_recipes`
- `CraftingService` 提供 `recipe_unlocked` / `missing_ingredients` / `can_craft`
- 武器配件已预留 `required_skill_id` / `required_skill_level` / `required_items`

### 5.12 main 场景全物品测试

`scenes/main.tscn` 的 `GroundLoot`：

```text
spawn_all_items = true
```

`GroundLootSpawner` 遍历 `ContentRegistry.all_ids()`，把所有已注册物品按网格摆在出生点左侧：

- 物品 / 弹药 / 医疗 / 装备
- 武器（带满弹匣/耐久）
- 武器配件
- 身体变异 / 器官改造

新增物品会自动出现，不需要改场景。  
旧的单武器/单弹药模式仍可用 `spawn_all_items = false` 恢复。

### 5.13 武器改名 / 改装详情

`WeaponState.custom_name`：

- 非空时优先显示
- `WeaponData.display_name` 永不修改
- 留空恢复原名
- 随武器实例保存/掉落/交易

`ItemStack.get_display_name()` 统一给 HUD、武器槽、背包行、详情、掉落物、搜刮、工作台提供名字。

右键武器 → “武器改名”：
- 基地仓库/背包/武器槽
- 局内 Tab 背包/武器槽
- 最多 24 字符，留空恢复原名

武器详情：
- 显示原名
- 逐槽显示：枪口/瞄具/握把/弹匣/枪托/连发组件及已装部件
- 已装配件、改装后人机/上抬/弹匣
这样能看出哪把枪改过、装了什么。

### 5.14 连发覆盖 / 护甲耐久

连发：

```gdscript
AttachmentData.fire_mode_override = INHERIT / SEMI / FULL_AUTO
```

- 改件覆盖武器 `.tres` 的 `auto_fire`
- `pistol_full_auto` 为 FULL_AUTO
- `WeaponController` 用 `AttachmentService.get_effective_auto_fire()`
- 原 `WeaponData.auto_fire` 不被修改

护甲耐久：

```gdscript
GearData.max_durability = 100
GearData.durability_loss_mult = 0.25
ItemStack.durability = -1（未初始化）
```

- 有效护甲 = `armor_value × current/max`
- 受伤时按 `伤害 × durability_loss_mult` 掉耐久
- 耐久 0 后不再减伤
- 基地右键装备 → “修理装备”，花费 `ceil((max-current)×2)` 资金
- 详情/装备槽 tooltip 显示耐久
- 耐久随装备存档

### 5.15 敌人战术组件（v1.40）

模块化设计，不改状态机核心：

```text
EnemyTacticsData（Resource）
  enabled / squad_radius / update_interval
  cover_search_radius / cover_candidates
  flank_distance / prefer_cover_roles

EnemyTacticsComponent（Node，enemy.tscn 的 Tactics）
  Role: POINT / FLANK / SUPPORT
  get_move_target(default)
  get_role_name()
  has_cover() / get_cover_position()
```

规则：

- `EnemyData.squad_id` 相同、且在 `squad_radius` 内的敌人组成小队
- 按实例 id 排序分配角色：point / flank / support
- FLANK：玩家侧翼目标
- SUPPORT：向玩家方向做射线找遮挡点，站掩体
- `Enemy.move_towards_player()` 和远程攻击状态通过 `get_tactical_move_target()` 使用
- 没有 `EnemyData.tactics` 的旧敌人行为不变

示例：

```text
data/tactics/scav_squad.tres
data/enemies/ranged_scav_rifle_tactical.tres
```

`ranged_scav_rifle_tactical` 已加入灰盒地图敌人池。

未来扩展：压制/撤退/包抄角色只需扩展组件和角色，不改 Enemy 核心。

### 5.16 AI 导演 / 战术测试场（v1.41）

新增 `EnemyDirector`（独立 Node，挂在 main.tscn）：

```gdscript
min_alive = 2
max_alive = 6
wave_size = 2
reinforcement_interval = 12
```

- 统计存活敌人
- 低于 min_alive 且冷却结束 → 从 `enemy_spawn` 补人
- 不超过 max_alive
- 阵容来自 `MapData.enemy_roster_ids` / `enemy_scene`
- 只负责补人，不控制单个敌人状态机

测试场 `scenes/main.tscn` 新增 `Map/TacticalArena`：

- 4 组掩体 StaticBody3D
- 每组一个 `enemy_cover` Marker3D
- 位置在 x≈34~40，避开物品区和普通敌人测试点
- 保留 9 个刷怪点与全物品展示

掩体查找优先级：

1. 地图作者摆放的 `enemy_cover`
2. 没有标记时才做射线采样

### 5.17 敌人部位命中盒（v1.42）

`enemy.tscn` 新增 `Hitboxes`：

```text
Head / Thorax / Stomach / LeftArm / RightArm / LeftLeg / RightLeg
每个是独立 StaticBody3D，layer 2
```

- 主胶囊 `collision_layer = 0`：只负责移动/世界碰撞，不再挡子弹
- `EnemyHitbox.take_damage()` → `Enemy.take_damage_part()`
- `HealthComponent.take_damage()` 新增可选 `part_id`
- 死亡后命中盒关闭，主胶囊切到 Interactable 层供搜刮

详见 `docs/敌人命中盒.md`。

### 5.18 难度 / 机械肢体 / 弹药类型（v1.43）

#### 难度

`DifficultySettings`：

```gdscript
preset: EASY / NORMAL / HARD / CUSTOM
loot_multiplier
enemy_accuracy_multiplier
enemy_aim_time_multiplier
modification_failure_multiplier
permanent_loss_recovery_multiplier
```

- 新游戏选完栏位后打开 `DifficultyPanel`
- 5 个选项独立选择；简单/标准/困难只负责填值
- `Profile.difficulty` 随存档保存
- 物资倍率作用于 `LootService`
- 精准倍率缩放敌人散布；瞄准时间倍率缩放射击间隔
- 改造失败率 = `BodyModifierData.install_risk × 难度倍率`
- 失败会损失本体+材料，但不会安装
- 永久损失找回成本倍率已预留，后续接入找回系统

#### 机械肢体

`BodyModifierData`：

```gdscript
replace_limb
limb_type: BIOLOGICAL / MECHANICAL
limb_speed_multiplier / limb_jump_multiplier
install_risk
```

- 医疗终端安装后，`HealthComponent.part_types` 把该部位改成机械
- 机械部位吃 `AmmoData.damage_vs_mechanical`，不吃生物系数
- 示例：机械左腿、机械右臂
- 假肢仍然走器官槽/医疗终端/材料/技能，不新增独立系统

#### 弹药类型

`AmmoData`：

```gdscript
damage_vs_biological
damage_vs_mechanical
damage_vs_armor
```

伤害链：

```text
Projectile → EnemyHitbox/Player
  → Enemy.take_damage_part_typed / Player.take_damage_typed
  → HealthComponent.take_damage(..., part_id, damage_profile)
```

- 生物/机械按部位类型取系数
- 护甲系数乘到护甲耐久损失
- 9mm：生物 1.0 / 机械 0.65 / 护甲 0.8
- 7.62：生物 1.15 / 机械 1.0 / 护甲 1.25

### 5.19 制造深度 / 残废占位（v1.44）

制造：

```text
ToolData.qualities = ["cutting:1", "sewing:1"]
CraftRecipeData:
  station_tier
  required_qualities
  craft_time
  batch_max
  disassemble_yield
Profile.workbench_tier
```

- 工作台 T1~T3，花资金升级
- 工具品质不足时配方不可制造
- 制造有耗时，可批量
- 可拆解成品返还材料
- 示例：
  - 手术包：T1 / cutting:1 / 1.5 秒 / 批量3
  - 医疗包：T2 / cutting:2 / 2 秒 / 批量2
  - 高级制造工具：cutting:2 / sewing:2 / welding:1

残废：

```gdscript
GameFeatures.DISABILITY_ENABLED = false
```

- `Profile.blacked_parts`、`HealthComponent.apply_blacked_parts()` 已预留
- 默认仍用手术包恢复黑肢
- 机械肢体资源保留，等残废系统启用

变异：

```gdscript
GameFeatures.MUTATIONS_ENABLED = false
```

- 只留占位，不新增独立变异系统

### 5.20 工具链 / 特殊弹药 / 弹种切换（v1.45）

制造工具链：

```text
基础制造工具      cutting:1 sewing:1
精密切割工具      cutting:2 sewing:1
缝纫工作站        sewing:2 cutting:1
高级制造工具      cutting:2 sewing:2 welding:1
```

配方示例：

```text
精密切割工具：T2 / cutting:1+sewing:1 / 废旧金属3+绷带1
缝纫工作站：  T2 / sewing:1 / 废旧金属3+绷带2
高级制造工具：T3 / cutting:2+sewing:2 / 精密切割+缝纫站+废旧金属2
```

特殊弹药：

```text
9mm 穿甲弹：T2 / cutting:1 / 标准9mm10+废旧金属1 -> 10发
7.62 穿甲弹：T3 / cutting:2 / 标准7.62 10+废旧金属2 -> 10发
```

弹种切换：

- `WeaponState.preferred_ammo_id`：下一次换弹选择的弹种
- `loaded_ammo_id`：当前弹匣实际弹种
- R：普通换弹
- X：打开弹种选择 UI，只列已拥有弹种
- 右键武器：`更改弹种`，弹出同口径列表
- HUD 备弹行显示当前弹种

### 5.21 伤害控制器 / 武器耐久（v1.46）

武器 `.tres`：

```gdscript
max_durability
durability_loss_per_shot
durability_accuracy_threshold
durability_max_spread_multiplier
jam_threshold / jam_chance   # 卡壳占位，暂不实装
```

- 每发掉耐久
- 低于阈值后散布线性放大
- 维修回满，**不降低耐久上限**
- 基地右键武器 `修理`

`DamageController`（玩家/敌人场景各一个 Node）：

```text
AmmoData 效果
  → Projectile damage_profile.effects
  → Player/Enemy.take_damage_typed
  → DamageController
```

当前效果：

- `bleed`：生物部位，机械免疫
- `burn`：生物/机械都可
- 0.5 秒 tick

新增弹种：

```text
9mm 空尖弹：流血
7.62 燃烧弹：燃烧
```

伤害链仍保持：

```text
AmmoData 生物/机械/护甲系数
  + 部位类型
  + 护甲减伤
  + DamageController 持续效果
```

### 5.22 状态效果 UI / 毒 / EMP / 治疗道具（v1.47）

DamageController 扩展：

```text
bleed  生物
poison 生物
burn   生物/机械
emp    机械
```

`get_effects_snapshot()` 提供给 HUD。

HUD 左下显示：

```text
流血 3.2s
燃烧 1.5s
中毒 5.0s
EMP 干扰 2.1s
```

新增弹种：

```text
9mm 毒素弹：中毒
7.62 EMP 弹：EMP
```

新增治疗道具：

```text
止血带：解除流血
烧伤药膏：解除燃烧
解毒剂：解除中毒
```

使用规则：

- 生命已满但身上有对应状态时，仍可使用
- 治疗道具只解除状态，不恢复生命
- 道具配方进入 T1/T2 制造

### 5.23 状态抗性 / 弹种入口（v1.48→v1.52）

状态抗性来源：

```gdscript
BodyModifierData.status_resistance = {"bleed": 0.35, "burn": 0.2}
GearData.status_resistance = {"burn": 0.25}
```

- `HealthComponent.get_status_resistance(effect_id)` 取身体改造/装备的最高抗性
- `DamageController` 施加效果时：
  `实际概率 = 基础概率 × (1 - 抗性)`
- 抗性 1.0 = 完全免疫
- 铁皮变异提供流血/中毒抗性
- 重型防护服提供燃烧/流血抗性

弹种入口：

- R 只负责普通换弹
- X 打开弹种选择 UI；只列已拥有弹种
- 切换时旧弹匣子弹退回背包，再从背包装填新弹种
- 没有第二种可切换弹种时隐藏 X 入口
- 不会凭空生成或吞子弹

### 5.24 物资刷新点 / 可搜索容器（v1.49）

两个场景：

```text
scenes/loot/loot_spawn_point.tscn
scenes/loot/loot_container.tscn
```

挂在场景里，指定 `pool: LootPoolData`：

```gdscript
loot_table              # 基础权重池
valuable_table          # 贵重池
valuable_chance         # 贵重率
count_multiplier        # 数量倍率
max_total_stacks        # 总堆数上限
empty_chance            # 空箱率
```

- 刷新点：进入场景直接在地面生成 `PickupItem`
- 容器：E 搜索，复用 `LootWindow`
- 两者可用不同 `.tres` 得到不同物资池/权重/数量/贵重率
- 灰盒 `LootTest` 已放 3 个刷新点 + 3 个容器

### 5.25 塔科夫式武器详情 / 转接口（v1.51）

右键武器 `查看` 打开 `WeaponInfoPanel`：

- 左侧：图标、类型、口径、弹匣、耐久、弹种、人机、后坐、散布、已装配件
- 右侧：逐槽改装，可直接安装/卸下
- 基地/局内都可用；局内仍遵守 `requires_workbench`

转接口：

```gdscript
AttachmentData.tags
AttachmentData.adapter_slot_id
AttachmentData.adapter_allowed_tags
WeaponState.attachment_parents
```

示范：

```text
步枪 stock 接口
  └── stock_adapter（枪托转接口）
        └── pistol_stock（手枪枪托）
```

- 父配件 + 子配件都计入标签/属性
- 卸下父配件会连带子配件
- 手枪枪托不能直接装步枪，必须经过转接口

### 5.26 Tab 界面 / 快捷栏（v1.53→v1.54）

Tab 面板：

```text
顶部：技能 / 改造情况 / 日志（3 个紧凑按钮）
左侧：装备 + 健康状态（可滚动）
右侧：背包
```

- 顶部按钮只占一行，点击弹出二级界面
- 二级界面：遮罩 + 居中面板，一次只显示一页
- `Esc` 先关二级界面，再关 Tab 面板
- 改造情况**仅显示身体改造**（已装改造 + 部位生物/机械），不含武器配件
- HUD 武器名/图标/弹药/备弹 `z_index=20`，不再被武器贴图遮挡
- `GameLog` Autoload 记录技能经验/升级
- 快捷栏 1-0：
  - `Profile.quick_items` 持久化
  - 有图标显示图标，无图标显示名字
  - 数字键使用绑定的消耗品
  - 有绑定时不再触发武器热键切换

### 5.27 快捷栏完善 / CC0 音乐与美术（v1.55）

快捷栏：

- 每格显示剩余数量 `×N`，用完显示“无”并变暗
- 左键点击格子直接用，右键格子弹出绑定菜单
- 右键菜单列出背包里的消耗品，可选“清除绑定”
- 使用后格子高亮 0.35 秒，底部提示 2.6 秒
- 暂停（Tab 打开）时不响应数字键，避免误用

HUD 布局：

- 武器名/图标/弹药/备弹移到右上角，不再与手持武器重叠
- 弹种 X 按钮紧随其后

CC0 素材：

```text
audio/music/menu_ambient.ogg / battle_theme_a.mp3
audio/music/ambient_mysterious.mp3 / crystal_cave.mp3
sprites/ui/menu_background.png / panel_texture.png
```

- `data/music/*.tres` 自动入库，音乐播放器直接可选（共 7 首）
- `UiSkin` 统一应用星空背景与石材面板，贴图缺失自动退回纯色
- 来源见 `docs/素材来源与授权.md`（全部 CC0）

### 5.28 快捷栏缩放 / 武器热键 / 太空天空盒（v1.56）

快捷栏：

- 整体缩到 60%：格子 38×44，文字 8px，面板宽 400
- 武器已占用的数字键也显示在快捷栏：武器图标或名字 + 琥珀色边框 + “武器”
- 快捷物品优先：同一格既绑物品又被武器占用时，显示物品
- 名字过长自动省略，不再溢出格子

太空天空盒：

```text
data/sky/space_sky.gdshader   # 程序化：深空渐变 + 星云 + 银河带 + 三层星点 + 火星
data/sky/space_sky.tres       # Sky 资源，直接拖进 WorldEnvironment
```

火星景观（v1.57）：

- 玩家始终在空间站上，**所有地图共用同一份天空资源与同一组参数**
- 火星：盘面投影球体法线 + 太阳方向明暗面 + 条纹/噪声地表 + 极冠 + 大气边缘辉光
- `planet_enabled / planet_direction / planet_size / planet_color_* / sun_direction` 可调
- 火星会遮挡背后的星云和星点

已加载到（同一份 `space_sky.tres`）：

- `scenes/main.tscn`（灰盒关卡）
- `scenes/maps/map_template.tscn`（地图模板）
- `scenes/maps/map_1.tscn`（模板实例）

Tab 面板高度收窄到 548，底部与快捷栏之间留出空隙，不再遮挡。

环境同时设置冷色环境光（`ambient_light_source=COLOR`，能量 0.55），
避免星空变暗后关卡也看不清。

### 5.29 敌人立绘 / 霰弹枪（v1.58）

敌人立绘（临时占位）：

```text
sprites/enemies/scifi_marine.png   # CC0 科幻陆战队员
```

- `enemy.tscn` 新增 `BodySprite`（`Sprite3D`，billboard，始终朝向镜头）
- 有立绘时自动隐藏胶囊网格；受击闪红改为立绘染色
- 死亡时立绘放倒并贴近地面
- `EnemyData.sprite / sprite_modulate / sprite_height / hide_mesh` 可按种类覆盖

霰弹枪：

```text
data/weapons/shotgun.tres        # shotgun_pump
data/weapons/frames/shotgun_frames.tres
data/items/ammo_12ga.tres
```

- `AmmoData.pellets_per_shot = 8`（弹丸数写在**子弹**里）、`WeaponData.spread_angle = 6.5`
- 一次开火消耗 1 发弹匣弹药；每颗弹丸独立随机方向与命中判定，伤害来自 12ga 弹药（9/颗）
- 泵动：`bolt_action = true` + 拉栓音效；换弹 3.2 秒
- 新档仓库自带霰弹枪 + 24 发 12ga，武器补给箱也会刷

多发弹丸是**数据驱动**的：换个弹种（如独头弹 `pellets_per_shot = 1`）即可切换，
武器侧只负责 `spread_angle`，`WeaponController._spawn_projectile()` 不需要改动。

### 5.30 投射物外观（v1.59）

原来的灰模小球（半径 0.05、默认材质）换成小型曳光弹：

```text
弹芯：0.02 自发光小球（unshaded + emission）
拖尾：加色混合细长盒，沿飞行方向向后
光源：可选点光源，按武器开关
```

每把枪可指定样式：

```gdscript
WeaponData.projectile_visual: ProjectileVisualData   # 空 = 默认样式
ProjectileVisualData: radius / core_color / emission_energy
                      trail_* / light_*
```

现有配置：

| 武器 | 特点 |
|---|---|
| 手枪 M9 | 小、暖黄、短拖尾、无光 |
| AK-47 | 橙红、长拖尾、弱光 |
| 泵动霰弹枪 | 亮黄白、粗短拖尾、稍强光 |
| 未配置 | 默认暖白小曳光 |

敌人用同一套数据，弹丸外观与玩家一致。

### 5.31 换弹读条 / 两段式（v1.60）

HUD 底部（快捷栏上方）新增换弹读条：

| 情况 | 表现 |
|---|---|
| 普通换弹 | 一条读条，标签“换弹” |
| 两段式第一段 | 左段（琥珀）推进，标签“退壳” |
| 两段式第二段 | 左段满格 + 右段（青色）推进，标签“装填” |

分段宽度按 `WeaponData.reload_stage_split` 分配（霰弹枪 0.4）。

武器 `.tres` 可配置：

```gdscript
two_stage_reload = true
reload_stage_split = 0.4
reload_animation / reload_empty_animation / reload_tactical_animation
reload_stage_1_animation / reload_stage_2_animation
```

切枪保留阶段：

- 第一段/第二段中途切枪 → 阶段与剩余时间写入 `WeaponState`
- 切回来从保存的阶段继续（第二段就播第二段动画）
- 两段读完 → 清空阶段、读条隐藏

读取接口：

```gdscript
WeaponController.get_reload_progress()
  → { active, two_stage, stage, stage_progress, overall, split }
```

### 5.32 逐发装填（v1.61）

```gdscript
per_round_reload = true
per_round_load_time = 0.55
per_round_animation = &"reload_stage_2"
bulk_reload_below = 0       # 弹匣低于该值时一次多装；0 = 永远逐发
```

- 每完成一发才扣 1 发备弹、弹匣 +1（前两种换弹是一次补满）
- 每发播放自己的动画与音效，HUD 读条按 **每发一段** 分割
- 切枪会取消逐发装填，但已装进去的子弹保留
- 栓动步枪：`bulk_reload_below = 3`，残弹 <3 时一次多装，≥3 时逐发

`get_reload_progress()` 增加：

```gdscript
mode: "single" | "two_stage" | "per_round"
rounds_total / rounds_done
```

### 5.33 太空船内部 GridMap 模块（v1.62）

```text
data/gridmap/spaceship_interior_meshlib.tres   # 6 个图块
scenes/map_kit/spaceship_interior_palette.tscn # 调色板预览
scenes/map_kit/spaceship_interior_demo.tscn    # 示例房间
tools/build_spaceship_meshlib.gd               # 生成器（headless 运行）
```

| 图块 | 说明 |
|---|---|
| `floor_plate` | 橄榄绿钢板 + 钢压条 + 防滑橡胶 + 黄铜铆钉 |
| `wall_panel` | 墙板 + 双面加强筋 + 管线 + 铆钉 |
| `wall_window` | **落地窗**：钢框 + 中挺 + 透明玻璃 + 黄铜窗台 |
| `door_frame` | 门柱 + 门楣 + 门槛，中间留 1.4×1.7m 洞口 |
| `stairs` | 4 级台阶（0.5m/级）+ 钢踏面 + 扶手柱 |
| `ceiling_panel` | 深橄榄顶板 + 自发光灯板 |

- 格子 2m，模块按「占据本格 -1~+1m」建模：地板/墙/门框同层（y=0），天花板在 y=1
- 二战工业风：军漆绿 + 裸钢 + 黄铜 + 橡胶
- 风格/尺寸改完重跑生成器即可，不用手改 `.tres`

示例房间 `ShipInterior` 已实例到 `main.tscn`（悬空展示窗外天空盒）。

### 5.34 穿着与容器（v1.63）

CDDA 式穿着：

```gdscript
GearData.covers / layer / encumbrance / encumbrance_profile
EquipmentComponent.get_encumbrance(part) / get_total_encumbrance()
```

- 累赘影响移速（最多 −35%）与散布（最多 ×1.6）

每件衣服独立容器：

```gdscript
GearData.storage_volume / storage_max_weight / storage_accepts
ItemStack.contents
ItemContainerService.store / take_at / can_store
```

- 存在衣服里的东西不占背包容积
- 丢弃/脱下时整个 ItemStack 带走内容
- 地上的容器按 E 可搜刮，能逐件拿或「拿走整个容器」
- 存读档递归序列化 contents

---

## 6. 核心数据类

| 类 | 关键字段 |
|---|---|
| `ItemData` | id, display_name, description, icon, volume, weight, max_stack, base_value, item_type, caliber, craft_recipe |
| `WeaponData` | weapon_class, fire_rate, max_ammo, reload_time, auto_fire, spread_angle, projectile_visual, two_stage_reload, per_round_reload, per_round_load_time, bulk_reload_below, max_durability, durability_loss_per_shot, durability_accuracy_threshold, durability_max_spread_multiplier, 卡壳占位, projectile_scene, sprite_frames, 音效, 后坐力, ergonomics, mod_slots, tags, 近战参数 |
| `WeaponState` | magazine_ammo, loaded_ammo_id, preferred_ammo_id, current_durability, reload_stage, installed_attachments, attachment_parents, hotkey, custom_name |
| `ItemStack` | item, count, weapon_state, durability, contents（容器内物品） |
| `GearData` | gear_slot, armor_value, armor_profile, max_durability, durability_loss_mult, status_resistance, covered_slots, covers, layer, encumbrance, encumbrance_profile, warmth, storage_volume, storage_max_weight, storage_accepts |
| `AttachmentData` | slot_id, tags, granted_tags, adapter_slot_id, adapter_allowed_tags, weapon_overlay, visuals, fire_mode_override, 属性修正, requires_workbench, required_skill_id/level, required_items |
| `AttachmentVisualData` | weapon_id, frames, texture, offset, scale, rotation, z_index, behind, hide_on_animations |
| `BodyModifierData` | id, display_name, description, category, part_id, health_bonus, damage_multiplier, tags, replace_limb, limb_type, install_risk, status_resistance, requires_medical_terminal, required_skill_id/level, required_items |
| `DifficultySettings` | preset, loot_multiplier, enemy_accuracy_multiplier, enemy_aim_time_multiplier, modification_failure_multiplier, permanent_loss_recovery_multiplier |
| `AmmoData` | damage, pellets_per_shot, is_default, damage_vs_biological, damage_vs_mechanical, damage_vs_armor, bleed/burn/poison/emp 效果, projectile_speed, gravity, whiz_sound |
| `ConsumableData` | heal_amount, use_time, restore_blacked_parts, cure_bleed/burn/poison/emp |
| `CraftIngredientData` | item_id, count |
| `CraftRecipeData` | required_skill_id, required_skill_level, requires_known_recipe, ingredients, station_tier, required_qualities, craft_time, batch_max, output_count, disassemble_yield |
| `ToolData` | tool_type（CRAFTING/GUNSMITHING/MEDICAL）, qualities |
| `Profile` | stash, equipped_weapons[4], backpack, equipment, skills, body_modifications, known_recipes, workbench_tools, workbench_tier, medical_tool, npc_affinity, unlocked_maps, currency, death_drop_mode, stats, quick_items[10] |
| `EquipmentSlotData` | id, display_name, kind（WEAPON_LONG/WEAPON_SIDEARM/GEAR/CYBERWARE）, gear_slot, order |
| `EnemyData` | id, display_name, max_health, behavior, squad_id, tactics, 感知/攻击/巡逻, 装备, 掉落, sprite, sprite_modulate, sprite_height, hide_mesh |
| `EnemyTacticsData` | enabled, squad_radius, cover_search_radius, flank_distance, use_cover_markers |
| `MapData` | id, display_name, scene, min_level, enemy_roster, music |
| `LootPoolData` | loot_table, valuable_table, valuable_chance, count_multiplier, max_total_stacks, empty_chance |
| `SkillData` | id, display_name, max_level, base_exp, exp_multiplier |

---

## 7. 内容扩展工作流

| 要加什么 | 放哪里 | 关键点 |
|---|---|---|
| 物品 | `data/items/*.tres` | `ItemData`，id 唯一 |
| 武器 | `data/weapons/*.tres` | `WeaponData`，弹道/音效/动画/后坐力 |
| 配件 | `data/attachments/*.tres` | `AttachmentData`，`slot_id` 对应武器接口 |
| 身体改造 | `data/body_modifications/*.tres` | `BodyModifierData`，也是物品；category/part_id/医疗等级/材料 |
| 机械肢体 | `data/body_modifications/*.tres` | `replace_limb=true`、`limb_type=MECHANICAL` |
| 弹药 | `data/items/ammo_*.tres` | `AmmoData`，生物/机械/护甲伤害系数 |
| 制造配方 | 物品 `.tres` 的 `craft_recipe` | `CraftRecipeData`，技能/配方/材料/工作台等级/品质/时间/批量/拆解 |
| 工具 | `data/items/*.tres` | `ToolData`，tool_type + qualities |
| 装备 | `data/items/*.tres` | `GearData`，`gear_slot` 对应布局 |
| 技能 | `data/skills/*.tres` | `SkillData`，id 与武器标签同名 |
| 敌人 | `data/enemies/*.tres` | `EnemyData` + 装备 + 掉落表；可选 `tactics` |
| 战术 | `data/tactics/*.tres` | `EnemyTacticsData`，小队/掩体/侧翼 |
| 掩体点 | 场景 Marker3D | 加入 `enemy_cover` 组，优先级高于程序采样 |
| 掉落表 | `data/loot/*.tres` | `LootTableData` / `LootEntryData` |
| 物资池 | `data/loot/pools/*.tres` | `LootPoolData`，挂到刷新点/容器 |
| 地图 | `data/maps/*.tres` + 场景 | `MapData`，刷怪点/撤离点/导航 |
| 装备布局 | `data/equipment/*.tres` | `EquipmentSlotData` 列表 |
| BGM | `data/music/*.tres` | `MusicTrackData`，WAV/OGG |

内容注册：

- 物品/武器/配件/身体改造：`ContentRegistry.ITEM_DIRS`
- 身体改造同时注册：`BODY_MOD_DIR` → `body_mods`
- 技能/敌人/地图/NPC/掉落/装备：各自目录
- 新内容不需要改注册代码

---

## 8. 测试与验收

### 8.1 套件（36 个，768 项）

| 套件 | 通过 |
|---|---|
| 集成 | 82 |
| 手感 | 27 |
| 敌人 | 30 |
| P9 | 21 |
| NPC | 28 |
| 物品 | 28 |
| 标签 | 23 |
| 换弹 | 23 |
| 界面 | 25 |
| 恢复 | 7 |
| 音乐 | 23 |
| 拖拽 | 10 |
| 武器 UI | 29 |
| Tab 界面/快捷栏 | 33 |
| 近战 | 18 |
| 互动 | 11 |
| 配件图层 | 9 |
| 生命装备 | 28 |
| 角色档案 | 23 |
| 医疗终端 | 24 |
| 黑肢/手术 | 11 |
| 制造/工作台 | 25 |
| 武器改名/详情 | 12 |
| 护甲耐久/连发覆盖 | 10 |
| 敌人战术 | 4 |
| AI 导演/测试场 | 7 |
| 敌人命中盒 | 8 |
| 难度/肢体/弹药类型 | 19 |
| 伤害控制器/武器耐久 | 23 |
| 物资刷新/容器 | 11 |
| 武器详情/转接口 | 12 |
| 霰弹枪/多弹丸 | 25 |
| 换弹读条/两段式 | 25 |
| 逐发装填 | 23 |
| 太空船内部模块 | 21 |
| 穿着与容器 | 30 |

### 8.2 运行方式

测试副本在仓库外，避免污染正式存档：

```text
_testbed/project.godot
  → config/name = doomlike_devtest
  → 注入对应 test runner autoload
```

```powershell
& $godot --headless --path $testbed --import
& $godot --headless --path $testbed --quit-after 20000
```

正式项目：

```powershell
& $godot --headless --path $proj --import
& $godot --headless --path $proj --export-release "Project-Zero-G" $out
```

测试只清 `doomlike_devtest` 的 profile，不碰正式存档。

---

## 9. 关键坑 / 约定

1. **Autoload 顺序不能改**：GameState 依赖 SaveSystem + ContentRegistry。
2. **碰撞层是位值**：player=1、enemy=2、world=4、projectile=8、interactable=16；不要填层号。
3. **尸体切换层**：Enemy 死亡后 Layer 改到 16、Mask=4，并加入 `lootable`。
4. **武器槽 4 个**，旧代码里的“3 个”是过期信息。
5. **CharacterPanel 的“改造”是身体变异/器官，不是武器配件**；武器改装是独立系统。
6. **局内角色档案不显示等级/技能**；只有身体改造。
7. **身体改造本体是 ItemData**；安装消耗本体+材料，卸下退回仓库；医疗等级来自 `medical` 技能。
8. **安装/卸下在基地医疗终端**，角色档案只查看。
9. **配件没有 frames/texture 就不显示**，不要做占位图。
10. **身体装备 covered_slots 只对 `gear_slot == "armor"` 生效**；其他部位填了也会被忽略。
11. **身体装备覆盖槽已有装备时，拒绝装备 body**；不自动顶掉。
12. **SpriteFrames 动画名要统一**：`idle/fire/reload/reload_empty/reload_tactical/reload_stage_1/reload_stage_2`。
13. **WAV 循环**用真实时长，不用压缩后的 `data.size()`。
14. **导出用 `all_resources`**；动态资源 `.remap` 要处理。
15. **正式 user 数据目录**：`%APPDATA%\Godot\app_userdata\Project- Zero-G`；测试用 `doomlike_devtest`。
16. **UI 输入**：CharacterPanel / MedicalTerminalPanel 在 `_input` 消费 Tab/Esc，避免和 `UiState` 抢。
17. **Raid 结算后** UiState 不再响应 Tab/Esc/F1。
18. **黑肢惩罚**在 `HealthComponent.get_limb_penalties()`；玩家/敌人都读它，不要在各自脚本硬编码不同数值。
19. **手术包**用 `ConsumableData.restore_blacked_parts`；腹部/四肢可手术，头/胸不可手术。
20. **main 全物品**靠 `GroundLoot.spawn_all_items` 动态生成；新增物品自动出现，不要手写场景节点。
21. **武器配件 `requires_workbench=true`** 只能在基地工作台装卸；战局 `WeaponModPanel` 会拒绝。
22. **器官 `requires_medical_terminal=true`** 只能在基地医疗终端安装；false 可战局右键安装。
23. **工作台/医疗终端需要工具**：制造工具、改枪工具、医疗工具安装后不消耗；没有工具分支不可用。
24. **基地顶栏使用“设施”菜单**，不要继续往 TopHBox 塞独立按钮，否则会溢出屏幕。
25. **改名只写 `WeaponState.custom_name`**，不改 `WeaponData.display_name`；统一用 `ItemStack.get_display_name()`。
26. **连发改件用 `fire_mode_override`**，不要直接改 `WeaponData.auto_fire`。
27. **护甲耐久在 `ItemStack.durability`**，有效护甲按 current/max 缩放；基地“修理装备”恢复。
28. **敌人战术用 `EnemyTacticsComponent`**，状态机只读移动目标；不要往 Enemy 里继续堆 if/else。
29. **掩体优先用 `enemy_cover` 组 Marker3D**，程序射线只作为兜底。
30. **AI 导演 `EnemyDirector` 只补人/控节奏**，不直接控制单个敌人。
31. **新存档字段**要同时改 `Profile`、`SaveSystem`、`GameState._deep_copy`。
32. **新内容类型**要同时改 `ContentRegistry._content` 三张表、scan、register match。
33. **生产前冷导入 + 导出启动**，不要只跑编辑器。

---

## 10. 下一步路线

### 建议优先做

1. **敌人 AI 深化（下一步）**
   - 已有：小队角色、侧翼、掩体标记、AI 导演补人
   - 继续：压制、撤退、换弹掩护、掩体导航可达性
   - 与黑肢/受伤状态、听觉联动

2. **内容与地图**
   - 更多房间、撤离点、事件
   - 更多枪/配件/近战正式美术

3. **UI/UX 与音频**
   - 统一 Theme、物品分类/排序、本地化
   - 脚步/换弹/搜刮细分与 AI 听觉联动

### 不建议现在做

- 大规模 3D 化/换引擎
- 完整器官义体树（先把安装/卸下/存档/效果闭环跑通）
- 为配件组合烘焙整套枪图（分层已够）

---

## 11. 详细文档索引

| 主题 | 文档 |
|---|---|
| 身体部位/护甲/装备覆盖 | `docs/部位生命与装备覆盖.md` |
| 黑肢后果/手术 | `docs/黑肢后果与手术.md` |
| 身体改造与医疗终端 | `docs/身体改造与医疗终端.md` |
| 制造台/改枪台 | `docs/制造台与改枪台.md` |
| 武器改名/详情 | `docs/武器改名与详情.md` |
| 武器详情/转接口 | `docs/武器详情与转接口.md` |
| 投射物外观 | `docs/投射物外观.md` |
| 换弹动画/读条 | `docs/武器标签、技能与换弹动画.md` |
| 逐发装填 | `docs/逐发装填.md` |
| 太空船内部模块 | `docs/太空船内部模块.md` |
| 穿着与容器（CDDA） | `docs/穿着与容器.md` |
| 霰弹枪/多发弹丸 | `docs/霰弹枪与多弹丸.md` |
| 太空天空盒 | `docs/太空天空盒.md` |
| 素材来源/授权 | `docs/素材来源与授权.md` |
| Tab 界面/快捷栏 | `docs/Tab界面与快捷栏.md` |
| 弹种切换 | `docs/弹种切换.md` |
| 伤害控制器/武器耐久 | `docs/伤害控制器与武器耐久.md` |
| 物资刷新点/容器 | `docs/物资刷新点与容器.md` |
| 护甲耐久/连发覆盖 | `docs/护甲耐久与连发覆盖.md` |
| 角色档案 | `docs/角色档案.md` |
| 物品/武器/TRES制作 | `docs/物品与武器TRES.md` |
| 配件/2D图层 | `docs/配件与2D图层.md` |
| 敌人战术 | `docs/敌人AI战术.md` |
| AI 导演/测试场 | `docs/AI导演与战术测试场.md` |
| 敌人命中盒 | `docs/敌人命中盒.md` |
| 难度/机械肢体/弹药类型 | `docs/难度与肢体弹药.md` |
| 残废/变异占位 | `docs/残废与变异占位.md` |
| 设计讨论：制造/改造/变异 | `docs/设计讨论-制造改造变异.md` |
| 设计讨论：内容/三区域 | `docs/设计讨论-内容与三区域.md` |
| AI 美术工具 | `docs/AI美术工具清单.md` |
| 武器标签/技能/换弹 | `docs/武器标签、技能与换弹动画.md` |
| 武器快捷键/近战 | `docs/武器快捷键与近战.md` |
| 物品/拖拽/医疗 | `docs/物品右键菜单与消耗品.md`、`docs/物品拖拽.md` |
| 地图制作 | `docs/地图制作指南.md` |
| 导出 | `docs/导出地图与资源.md` |
| 音乐/音效 | `docs/音乐播放器与战斗音乐.md`、`docs/音效来源与许可.md` |
| NPC/经济 | `docs/NPC商人与好感度.md`、`docs/经济与商店.md` |
| 内容注册/Mod | `docs/ContentRegistry 与命名空间.md`、`docs/Mod 支持规划.md` |
| 互动 | `docs/互动提示与多物体选择.md` |
| 存档/主菜单 | `docs/主菜单与存档.md` |

---

文档版本：v1.64  
最后更新：2026-11-17，衣物改为纯容积容器（重量可超、超重扣移速），Tab 与仓库界面加入 PZ 式容器栏位。
