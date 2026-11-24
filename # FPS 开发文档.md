# Project: Zero-G · 开发文档 v2.18（精简版）

最后更新：2026-11-19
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

49 个套件，1128 项，全部通过。详见第 8 节。

---

## 2. 当前完成状态

| 模块 | 状态 | 说明 |
|---|---|---|
| 移动/射击/换弹 | ✅ | 摄像机、后坐力、武器摆动、弹道、弹匣/备弹 |
| 武器槽 | ✅ | 4 槽：0/1 长枪、2 手枪、3 近战；1~0 可配置 |
| 武器改装 | ✅ | 接口数据、属性修正、标签、配件 2D 图层；配件库拖拽、兼容红/绿高亮、转接口内部槽 |
| 生命系统 | ✅ | 7 部位、黑肢惩罚、手术包、头/胸致死、按部位护甲 |
| 装备覆盖 | ✅ | 头/身体/手/腿/弹挂；body 可覆盖并锁定其他槽 |
| 身体改造 | ✅ | 数据、存档、生命修正、医疗终端安装/卸下、技能限制 |
| 制造/改枪 | ✅ | 基地制造台、基地改枪台、工作台限制布尔值；通用配方数据 |
| 敌人 | ✅ | 近战/手枪/步枪 AI，感知、巡逻、搜索、装备、掉落、战术角色、AI 导演补人、7 部位命中盒 |
| 搜刮/互动 | ✅ | E 提示、多目标滚轮选择、尸体/掉落物 |
| 基地 | ✅ | 仓库/背包/装备/商人/改枪/地图/存档 |
| 角色档案 | ✅ | 基地等级+技能+身体改造；局内只看身体改造 |
| 地图 | ✅ | 模板、导航、刷怪点、撤离（模型/CSG 地形） |
| 经济/NPC | ✅ | 商人物品/好感度、价格、撤离津贴 |
| 音乐/音效 | ✅ | 基地/菜单/战斗音乐、交叉淡化、循环修复 |
| 存档 | ✅ | 3 栏位、备份、技能/装备/身体改造 |
| 自动化测试 | ✅ | 49 套件，1128 项 |

---

## 3. 目录结构

```text
D:\doomlike\Project Zero-G\
├── project.godot / export_presets.cfg
├── # FPS 开发文档.md
├── docs/                       # 操作指南 / 开发参考 / 规划讨论
├── scenes/
│   ├── main.tscn / base.tscn   # 局内地图 / 基地
│   ├── entities/               # player / enemy / pickup / projectile / impact
│   ├── loot/                   # 容器 / 刷新点
│   ├── maps/                   # 地图模板（templates/）
│   └── ui/                     # HUD / 面板 / 菜单
├── scripts/
│   ├── base/                   # 基地 UI
│   ├── data/                   # 数据类
│   ├── entities/               # 玩家 / 敌人 / 武器
│   ├── map/                    # 导航
│   ├── raid/                   # Raid 流程 / 装备 / 技能
│   ├── services/               # Autoload / 静态服务
│   ├── ui/                     # HUD / 面板
│   └── world/                  # 世界交互（容器 / 刷新点）
├── data/
│   ├── items/ ammo/ tools/ weapons/ attachments/ body_modifications/
│   ├── equipment/ enemies/ maps/ npcs/ loot/ skills/ music/ economy/
│   ├── projectiles/ sky/ tactics/ templates/ func_godot/
├── audio/                      # music / sfx
├── sprites/                    # enemies / items / npcs / ui / weapons
├── textures/                   # 世界贴图 / 调色板 / 开发网格
├── maps/                       # TrenchBroom 源文件
├── ui/                         # 全局主题
├── addons/                     # FuncGodot
├── tools/                      # 编辑器辅助
└── tests/                      # 外部测试依赖说明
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
| WASD / Space | 移动 / 跳跃（跳跃消耗 8 点体力） |
| Shift（按住） | 奔跑（消耗体力） |
| C（按住，可改键） | 下蹲（降低视角 / 移速减半） |
| 左键 | 射击 / 近战 |
| 右键（按住 / 切换） | 瞄准：FOV 拉近，武器/配件切瞄准动画 |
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
- 口径按实际弹种命名：`9x19` / `7.62x39` / `7.62x51` / `12ga`（见 5.41）
- HUD 显示武器图标、弹匣/备弹；近战显示“近战”

### 5.3 武器改装

- `WeaponData.modding_enabled` + `mod_slots`
- `WeaponModSlotData`：接口 id、显示名、`enabled`、`allowed_tags`
- `AttachmentData`：槽、标签、属性修正、`visuals`；`spread_delta/spread_mult` 加减散布
- 安装/卸下由 `AttachmentService` 统一处理
- 有效散布：`AttachmentService.get_effective_spread()`，见 5.40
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

- 地形用模型 / CSG / 场景实例拼装
- `map_template.tscn` 复制
- 导航烘焙、玩家出生、敌人巡逻点、撤离点
- `MapData`：地图 id/显示名/场景/等级/敌人池/音乐
- 地图解锁只看等级要求
- 导出必须 `all_resources`，动态资源 `.remap` 已处理

详见 `docs/开发参考/地图制作指南.md`、`docs/开发参考/导出地图与资源.md`。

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

详见 `docs/开发参考/敌人命中盒.md`。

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
- 9×19mm：生物 1.0 / 机械 0.65 / 护甲 0.8
- 7.62×39mm：生物 1.15 / 机械 1.0 / 护甲 1.25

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
9×19mm 穿甲弹：T2 / cutting:1 / 标准 9×19mm ×10 + 废旧金属 ×1 -> 10发
7.62×39mm 穿甲弹：T3 / cutting:2 / 标准 7.62×39mm ×10 + 废旧金属 ×2 -> 10发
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
9×19mm 空尖弹：流血
7.62×39mm 燃烧弹：燃烧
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
9×19mm 毒素弹：中毒
7.62×39mm EMP 弹：EMP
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

拖拽/高亮/新转接类型见 5.39。

### 5.26 Tab 界面 / 快捷栏（v1.53→v1.54）

Tab 面板：

```text
顶部：技能 / 改造情况 / 日志（3 个紧凑按钮）
左侧：装备 + 健康状态（部位血条，和 HUD 同款；可滚动）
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
- `scenes/maps/templates/map_template.tscn`（地图模板）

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
data/items/ammo/ammo_12ga.tres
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

### 5.35 奔跑 / 体力 / 跳跃（v1.65→v1.66）

```gdscript
sprint_speed_base = 1.55      # 1 级奔跑倍率
stamina_max_base = 100.0
stamina_drain = 16.0          # 每秒消耗
stamina_regen_base = 11.0
stamina_regen_delay = 0.7
sprint_min_stamina = 15.0     # 起跑门槛，防体力见底后反复起跑
```

- Shift 奔跑：地面 + 有移动输入时生效，持续消耗体力
- 体力耗尽自动停止；重新起跑要回到 15 点以上（已在跑就只看是否耗尽）
- 停下 0.7 秒后按耐力等级恢复
- 奔跑脚步声更响（半径 14m，间隔 0.32s）

跳跃：

```gdscript
jump_stamina_cost = 8.0    # 每次跳跃消耗；不够就跳不起来
```

- Space 起跳走 `player.try_jump()`（输入与测试同一入口）
- 奔跑中起跳保持冲刺状态，空中不扣体力，落地继续跑
- 跳跃消耗同样计入耐力经验（每 5 点 1 经验）

技能：

| 技能 | 触发 | 效果 |
|---|---|---|
| `sprinting` 奔跑 | 奔跑每秒 +4 经验 | 倍率 `1.55 + 0.03×(lv-1)` |
| `endurance` 耐力 | 每累计消耗 5 体力 +1 经验（任何来源，零头保留） | 上限 `100 + 6×(lv-1)`；恢复 `11×(1+0.08×(lv-1))` |

HUD 血条下方新增体力条（奔跑橙 / 低体力红）。

### 5.36 右键瞄准（v1.66）

```gdscript
# WeaponData（每把枪自己的 .tres）
aim_fov = 50.0                 # 瞄准 FOV（基础 75）
aim_transition_speed = 14.0
aim_animation = &"aim"         # SpriteFrames 没这个动画就只缩放
aim_spread_multiplier = 0.6

# AttachmentVisualData（每个配件自己的 .tres）
aim_animation = &"aim"         # 配件瞄准贴图；没有 frames/texture 就不建图层
```

- 按住右键：相机 FOV 平滑拉近；松开回正
- 设置里可切「瞄准方式 = 右键切换」：点一次开镜、再点一次收镜
- 武器 2D 视图收枪（`WeaponSway.aim_offset`），开镜时摆动/后坐 ×0.45
- 武器/配件各自播自己的 `aim` 动画；**没有贴图就纯缩放**，不出现占位图
- 换弹时可保持瞄准；切近战/空手、打开界面自动收镜
- 接口：`weapon_controller.is_aiming() / toggle_aim() / get_aim_target_fov()`、`aim_changed` 信号

### 5.37 技能升级提示（v1.66）

- `EventBus.skill_leveled_up` → HUD 上方中央弹条：
  ```text
  技能提升
  奔跑  Lv.3
  ```
- 0.18s 淡入 → 1.7s 停留 → 0.45s 淡出；连续升级重新计时
- 手动接口 `hud.show_skill_toast(text)`

### 5.38 按键自定义 / 瞄准方式（v1.67）

设置菜单（主菜单 / 基地 / 暂停共用）新增：

- 瞄准方式：按住右键 / 右键切换
- 按键：「修改按键…」打开面板，14 个动作可改（含下蹲）；撞键自动交换，可恢复默认

```gdscript
Settings.BINDABLE_ACTIONS              # [{id, label}, ...]
Settings.get_action_binding_text(id)   # "Space"
Settings.set_action_binding(id, event) # 改键 + 写盘 + 撞键交换
Settings.reset_keybindings()
Settings.set_aim_mode(Settings.AimMode.HOLD / TOGGLE)
```

- 绑定存 `user://settings.cfg`：`[input] bind_<action>="key:32" / "mouse:2"`、`aim_mode=0/1`
- 启动时 `Settings._ready()` 抓项目默认 → 套用覆盖（不动 `project.godot`）
- 只改运行时 `InputMap`；键码用 `physical_keycode`，换键盘布局不跑偏

### 5.39 改枪体验深化（v1.68）

`WeaponInfoPanel` 右侧新增「配件库」（`AttachmentTray`），列出背包/仓库里的配件：

- **拖拽到接口**：`TrayChip`（拖拽源）→ `SlotDropCard`（接口卡片，`_can_drop_data`）
  - 卡片里的下拉框/安装/卸下按钮也转发拖拽（`_enable_card_drop`），拖到卡片中间也能装
  - 规则与下拉框一致：接口/标签匹配、占用、`requires_workbench`、技能要求
- **兼容性高亮**：拖拽中每帧读 `Viewport.gui_is_dragging()` + `gui_get_drag_data()`
  - 可装接口绿色边框，不兼容红色边框，松开恢复
  - 配件库里在这把武器上完全装不上的配件显示红字
- **转接口内部槽**：缩进卡片、默认青色边框（`INNER_BORDER`），同样可拖拽投放
- **新转接类型**：
  - `optic_rail_adapter`（瞄具导轨转接）→ 内部红点/4 倍镜；手枪滑套瞄具口只收这个
  - `magazine_adapter`（弹匣井转接）→ 内部弹鼓；步枪弹匣井开放
  - `scope_4x`（4 倍镜，`aim_fov_override = 28`）、`drum_mag`（弹容 +45）
- 倍镜 FOV：`AttachmentService.get_effective_aim_fov()` 取已装配件里最小的 FOV，开镜自动拉近

### 5.40 武器散布与配件修正（v1.69）

每把武器 `.tres` 自己配基础散布（`WeaponData.spread_angle`），配件在它基础上加减：

```text
有效散布 = (基础散布 + Σ配件 spread_delta) × Π配件 spread_mult
```

- `AttachmentData.spread_delta`（度，负=更准）、`spread_mult`（倍率，<1 更准）
- `AttachmentService.get_effective_spread()` 统一计算；父子配件都计入
- 出弹：`WeaponController._spawn_projectile()` 用 `get_current_spread_angle()`，再乘移动/黑肢/累赘/瞄准/耐久倍率；敌人多弹丸同样读有效值
- UI：武器详情 / 改枪面板显示 `散布 0.91°（基础 1.30°）`

基础值：AK 1.30°、手枪 1.80°、泵动 6.50°、双管 7.50°、栓动 0.35°。

新配件：长枪管（步枪「枪管」接口，×0.7）、短枪管（×1.45）、补偿器（枪口，delta −0.1、×0.9）；消音器补 ×0.9。

### 5.41 口径命名（v1.70）

统一改用真实弹种命名，方便以后增加新口径：

| 原 | 现 | 用在哪 |
|---|---|---|
| `9mm` | `9x19` | 手枪 |
| `7.62` | `7.62x39` | AK-47 等步枪弹 |
| —（新增） | `7.62x51` | 栓动步枪专用弹 `ammo_762x51` |
| `12ga` | `12ga` | 霰弹枪（暂不改，等确定是否分口径） |

- 弹药 id / 文件名跟着口径：`ammo_9x19`、`ammo_9x19_ap`、`_hollow`、`_toxic`；`ammo_762x39`、`_ap`、`_emp`、`_incendiary`；`ammo_762x51`
- 显示名写完整口径：`9×19mm 穿甲弹`、`7.62×39mm 步枪弹`、`7.62×51mm 步枪弹`
- 栓动步枪不再和 AK 共用 7.62：各自 `find_ammo_id_for_caliber()` 找自己的默认弹
- 老存档兼容：`ContentRegistry.LEGACY_ITEM_ALIASES` 把旧 id（`ammo_9mm`、`ammo_762` 等）注册成别名，仍能解析到新物品
- 新加口径：加一份 AmmoData（`caliber` 写口径）→ 武器 `.tres` 的 `caliber` 对齐即可

### 5.42 物品分类与排序（v1.71）

仓库、背包、局内 Tab 都加了分类条：

```text
分类 [全部 ▾]   排序 [按分类 ▾]      显示 12 / 34
```

- 分类：全部 / 武器 / 弹药 / 医疗 / 装备 / 配件 / 材料 / 工具 / 改造 / 战利品（按 `item_type`）
- 排序：按分类 / 按名称 / 按价值（`base_value × count`）/ 按重量 / 按数量
- 分类和排序写进 `settings.cfg` 的 `[ui]`，所有列表通过 `Settings.inventory_view_changed` 同步
- 行首带分类标签（`[武器] AK-47`），行色按分类区分
- 商人货架也有分类条：**独立**于仓库偏好，同时过滤「商品」和「收购」两份列表
- 两个商人（军需官 / 医疗官）已配 CC0 开源立绘：`sprites/npcs/quartermaster.png`、`medic.png`（Hyptosis · Cyberpunk Portraits · CC0）

关键点：只改变**显示顺序**，不动真实数组。`ItemCatalog.build_order()` 返回原数组下标；局内 `ItemList` 用 `set_item_metadata(row, real_index)` + `row_to_item_index()` 映射，拖拽/装填/转移的 index 仍然有效。

实现：`scripts/services/item_catalog.gd`、`scripts/ui/item_filter_bar.gd`；基地 `BaseScreen._refresh_stash/_refresh_backpack`、局内 `InventoryPanel._refresh_list`。

### 5.43 UI 主题与界面美化（v1.72 → v1.73）

统一主题：`ui/game_theme.tres`（由 `UiSkin.build_theme()` 生成），`project.godot` 的 `gui/theme/custom` 指向它。

- 调色板：深色钢铁底 `#0A0D12` / 卡片 `#13181F` / 边框 `#29333F` / 强调色琥珀 `#EDA640` / 正文 `#D9E3F0`
- 覆盖：Button / OptionButton / CheckBox / Panel / ProgressBar / ItemList / HSlider / PopupMenu / LineEdit / 滚动条 / 分隔线 / Tooltip
- 复选框图标：`sprites/ui/checkbox_*.png`（深底可见）
- HUD：左上状态区半透明底板、倒计时底板、受击屏幕边缘泛红（`DamageVignette`）
- HUD 生命显示：**移除总生命血条**，改为 7 个部位各自一条血条（名字 + 当前/上限 + 颜色：>60% 绿 / 30%~60% 黄 / <30% 红，黑肢显示「黑肢」+ 暗红空条）；体力条移到部位血条下方；`UiSkin.build_health_part_row()` 两处共用（HUD 两列 / Tab 面板单列）
- 菜单：主菜单星空缓慢推镜 + 标题辉光 + 琥珀分隔线；基地顶栏标题/资金/等级配色；设置/商人/武器详情标题统一
- 改主题流程：改 `UiSkin` → `--import` → `--script res://tools/make_ui_theme.gd` 重新生成 `ui/game_theme.tres`

### 5.44 下蹲与地图测试开关（v1.74）

**下蹲**（`C` 按住，可在设置里改键）：

- 胶囊从 1.8m 缩到 1.2m，碰撞体下移保持脚底位置；镜头从 0.9 → 0.25 平滑过渡
- 移速 ×0.5，蹲下不能奔跑；脚步声更轻（半径 4.5m，间隔 0.55s）
- 头顶有障碍时不能站起（`can_stand()` 用 `test_move` 向上 0.6m 检测）
- `main.tscn` 的 `Map/CrouchTest` 是测试墙：开口 1.35m，站立 1.8m 过不去，蹲下能过

**F1 调试开关**（`DebugPanel` 底部）：

| 开关 | 效果 |
|---|---|
| 上帝模式 | 玩家免伤；敌人 `can_see_player/has_target_in_sight` 返回 false、听不到脚步/枪声，已有目标会被 `force_calm()` 清掉 |
| 飞行 | 关闭碰撞（可穿墙）、无重力；空格上升，C/蹲键下降，速度 12 |
| 加速移动 | 移速 ×2.5（`get_move_speed_multiplier()`） |

三者都能随时开/关，关掉立即恢复；`player.set_god_mode/set_flying/set_debug_speed` 是统一入口，测试面板和自动化测试都走这里。

### 5.45 装备栏分层 UI（v1.75）

基地「穿着」区从 5 个固定槽位改成 **6 个身体部位**（头/躯干/手臂/腿/脚/手），按 CDDA 的 `covers + layer` 显示：

- 每张部位卡：部位名 + `N 层` + `累赘 X`（该部位所有衣服的 `get_encumbrance_for()` 相加；≥4 黄、≥8 红）
- 卡里每件衣服一行，按层从外到内排序（挂载 > 外套 > 基础 > 贴身），行首是层名
- **悬停**：行内显示名字，tooltip 给名字/层/覆盖/护甲/耐久/累赘；悬停高亮
- **左键拖动**：拖回仓库/背包/另一个部位（复用 `gear` 拖拽数据）
- **双击**：直接卸下到仓库
- **右键**：`ItemUI.open_context` 二级菜单（卸下装备 / 修理 / 查看 / 丢弃，容器还会多「打开容器」）
- **拖到部位卡片**：按 `GearData.gear_slot` 自动进对应槽，不覆盖该部位的衣服/弹药会被拒绝

实现：`scripts/base/gear_part_view.gd`（部位卡）、`scripts/base/gear_layer_chip.gd`（物品行）、`scenes/ui/gear_part.tscn`；`BaseScreen._build_gear_slots/_refresh_gear` 重建，`_on_gear_part_dropped` 负责落槽。旧 `gear_slot.tscn` 保留但基地不再使用。

### 5.46 工位工具槽 + 商人独立标签（v1.76）

**工具槽（像武器配件一样装到工位）**：

- 工作台：制造工具 / 改枪工具两个槽；医疗终端：医疗工具一个槽
- 槽位显示 `工具名 + 品质`，空槽提示「拖工具进来 · 点击选择」
- 下方「可用工具」架把仓库/背包里同类工具列成可拖动条目：
  - 拖到对应槽 → 安装（从仓库/背包扣 1 件，旧工具退回仓库）
  - 双击工具 → 直接安装
  - 点空槽 → 弹出列表选择；点已装槽 → 卸下退回仓库
- 数据仍是 `Profile.workbench_tools` / `medical_tool`，旧存档兼容
- 共用组件：`scripts/base/station_tool_slot.gd`、`station_tool_chip.gd`

**商人独立标签**：

- 顶栏「设施」菜单只保留：角色 / 医疗终端 / 工作台 / 音乐
- 「商人」恢复成顶栏独立按钮，不再藏在设施菜单里

制造功能的进一步改造见 `docs/制造功能改进研究-CDDA.md`。

### 5.47 制造：工具槽配置化 / 材料替代 / 即时完成（v1.77）

**工具槽改为配置驱动、对号入座**：

- `scripts/base/station_tool_layout.gd` 定义每个工位的槽位：
  - 工作台：`crafting` / `gunsmithing`
  - 医疗终端：`medical`
- 新增工具类型时只加一行配置，面板自动生成槽位；**类型不匹配拒绝安装**
- 不做通用槽，也不做工具充能

**材料替代组（机制先行，不新增替代材料数据）**：

- `CraftIngredientData.alternatives: Array[String]`
- `option_ids()` 返回主材料 + 替代项；`CraftingService.count_available()` 按组累加
- 制造消耗时优先主材料，不够再用替代项（`_consume_ingredient`）
- 配方卡显示「任一材料：A / B 2/2」，缺料红色
- 测试里用临时配方验证，没有往 `data/items` 加替代材料

**即时制造（贴合本项目节奏）**：

- 制造点击即完成，一次一件，产出 `output_count` 件
- 移除读条、批量数量框、`_crafting_busy` 与等待时间
- `craft_time` / `batch_max` 字段保留但标记为弃用，旧数据不报错
- 拆解同样是即时完成

### 5.49 没有换弹动画时的隐藏表现（v1.81）

- `WeaponView.play_reload()` 先检查 `has_reload_animation(anim_name)`：
  - `.tres` 动画名为空，或 SpriteFrames 里没有该动画（`reload_*` 变体允许回退到 `reload`）→ 进入隐藏模式
  - 隐藏 = 把整个 `WeaponView` 向下移出屏幕（0.18 秒缓动），武器和配件层一起移动
- 恢复时机：
  - `WeaponController._finish_reload()` / `_cancel_per_round_reload()` → `play_idle()` 移回
  - 切枪 `set_weapon_frames()`、取消换弹、播 idle 也会恢复
  - 隐藏期间切换瞄准不会提前把枪拉回来（`_is_playing_action()` 把隐藏视为进行中）
- 有动画的武器行为不变；不再对缺失动画刷 `push_warning`

测试：`WeaponReloadHideRunner`（15 项）覆盖空动画名、不存在的动画、隐藏/恢复坐标、瞄准不打断、有动画不隐藏。

### 5.50 武器耐久 1000 制（v1.82）

- `WeaponData.max_durability` 默认 **1000**，五把武器全部显式配 1000
- 每发损耗按原比例 ×10：手枪 4 / 步枪 3 / 栓动 8 / 霰弹 15 / 双管 12（总寿命不变）
- `WeaponState.current_durability` 默认 1000；旧存档（`Profile.VERSION < 4`）读档时 ×10 并 clamp 到新上限
- 维修费用改为 `缺失耐久 × 0.2`，和旧 100 制 `×2` 等价
- 护甲耐久仍是 100 制，未改

### 5.51 FuncGodot / TrenchBroom（v1.83 → v1.86）

- 安装 **FuncGodot 2025.12** 到 `addons/func_godot/`，MIT，来源 https://github.com/func-godot/func_godot_plugin/releases/tag/2025.12
- `project.godot` 的 `[editor_plugins]` 启用 `res://addons/func_godot/plugin.cfg`
- 已用 Godot 4.7.2 headless editor 验证插件加载无报错
- 后续地图流程：TrenchBroom 画 `.map` → FuncGodot 导入 → 实例进地图场景；`MapData` 继续指向场景
- 首次使用需要在 Godot 里配置 Local Config、项目 FGD、TrenchBroom Game Config，详见 `docs/开发参考/FuncGodot与TrenchBroom.md`

- 已配置：TB 游戏名 `Project: Zero-G`，配置输出 `D:\TrenchBroom\games\ProjectZeroG`，Game Path 为项目根目录
- 项目资源：`data/func_godot/project_zero_g_fgd.tres`（worldspawn/func_geo 碰撞层 4）、`project_zero_g_trenchbroom.tres`、`project_zero_g_map_settings.tres`
- 贴图目录 `textures/`（含 `dev_grid.png` 和 `palette.lmp`）；重新导出用 `tools/export_func_godot_config.gd`

### 5.52 两段式换弹切枪规则（v1.84）

- 切枪时 `_stash_reload_stage()` 只保存「完成到第几段」，**不再保存半段进度**
  - 还在第一段 → `reload_stage = 1`，`reload_stage_remaining = 完整第一段时长`
  - 已进第二段 → `reload_stage = 2`，`reload_stage_remaining = 完整第二段时长`
- 切回来 `_resume_two_stage_reload()`：按保存的段从该段**开头**重新开始，不会续半段
- 两段都完成 → 清空阶段、弹匣更新、加换弹经验（原逻辑不变）
- 单段换弹 / 逐发装填切枪行为不变

测试：`ReloadRunner` 27 项（新增切走后/切回后的完整段时长断言），`ReloadBarRunner` 25 项（更新为“第二段从头开始”）。

### 5.53 换弹补弹时机与音效（v1.85）

- 单段 / 两段式换弹**不再在开始时扣备弹、补弹匣**：
  - `_try_reload()` 只把 `pending_reload_ammo_id` / `pending_reload_amount` 写进 `WeaponState`
  - 换弹期间 HUD 弹药数保持旧值，读条走完才变满
- `_finish_reload()` → `_apply_pending_reload()`：按「容量缺口 / 待补数量 / 现有备弹」取最小，扣备弹、补弹匣、发 `ammo_changed`
- 切枪立即 `_reload_player.stop()`；两段式 pending 跟 `WeaponState` 保留，单段切枪视为取消并清空 pending
- 逐发装填不变：每装一发扣一发、HUD 每发更新

测试：`WeaponReloadRunner` 34 项、`WeaponAmmoRunner` 30 项、`PerRoundRunner` 24 项。

### 5.55 非人形 / 非生物敌人（v1.88）

两个独立维度：

- `EnemyData.body_plan`：`HUMANOID` / `QUADRUPED` / `DRONE` / `TURRET`
  - 决定碰撞体、占位网格、命中盒布局、移动方式、生命集中部位
  - 四足：头/胸/腹，80% 生命在胸部，NavMesh 地面
  - 无人机：头/胸，85% 在胸部，直线悬浮、无重力
  - 炮塔：头/胸，90% 在胸部，固定不移动、可转向
- `EnemyData.is_biological = false`：全身机械部位，免疫流血/中毒/燃烧，吃 EMP
- 非人形默认用带色占位网格；以后设 `sprite` 可换回立绘

新增示例：

| id | 体型 | 生物 | 行为 |
|---|---|---|---|
| `quadruped_scav` | 四足 | 是 | 近战 |
| `drone_scav` | 无人机 | 否 | 悬浮远程 |
| `turret_scav` | 炮塔 | 否 | 固定远程 |

已加入 `graybox` 地图阵容和 `RaidSession.DEFAULT_ROSTER`；详细加敌流程见 `docs/开发参考/非人形与非生物敌人.md`。

测试：`EnemyBodyPlanRunner` 16 项。

### 5.56 main 场景敌人图鉴（v1.89）

- `scenes/main.tscn` 新增 `EnemyShowcase` 节点，位置 `(-30, 0, 10)`，脚本 `scripts/ui/enemy_showcase.gd`
- 启动时自动读取 `ContentRegistry.all_enemies()`，每个敌人生成一个展示台 + 名称/体型/生物属性/HP 标签
- 展示敌人：
  - `process_mode = DISABLED`，不跑 AI/物理
  - 移出 `enemy` 组，不参与索敌/战术/命中统计
  - 命中盒与本体碰撞全部关闭，不会被玩家打到
- 加新敌人只需放 `data/enemies/*.tres`，重进 main 场景自动出现，无需改图鉴脚本
- 当前展示 7 个：4 个人形 + 四足 + 无人机 + 炮塔

测试：`EnemyBodyPlanRunner` 19 项（新增图鉴存在、展示全部敌人、不参与战斗三项）。

### 5.57 B 键射击模式（v1.90）

- `WeaponData.FireMode`：`SEMI` / `AUTO` / `DOUBLE`
- 新字段：
  - `has_special_fire_mode`：总开关，false 时 B 无效
  - `can_toggle_single_auto`：允许单发 ↔ 连发
  - `can_toggle_single_double`：允许单发 ↔ 双击发
- 每把武器模式存 `WeaponState.fire_mode`，切枪/存档保留
- B 键（可重绑，动作 id `fire_mode`）在允许模式里循环
- 双击发：一次扣 2 发、2 组弹丸同方向出膛、耐久 ×2；剩 1 发时只打 1 发
- 配件 `fire_mode_override` 仍优先于武器模式
- HUD 右下角 + 武器详情显示 `半自动 / 全自动 / 双击发`
- AK 配单发/连发，双管配单发/双击发

测试：`FireModeRunner` 17 项。

### 5.58 栓动步枪逐发装填修复（v1.91）

- 问题：`bolt_rifle.tres` 配了 `bulk_reload_below = 3`，残弹 <3（含空仓）时走“一次多装”，看起来像没有逐发装填
- 修复：`bulk_reload_below = 0`，栓动从空仓到 5 发全部逐发压弹
- `bulk_reload_below` 机制保留，供以后需要“低弹量一次多装”的武器使用
- HUD 每发一段读条、每发扣 1 备弹、切枪取消但保留已装子弹均不变

测试：`PerRoundRunner` 26 项（新增低弹量 2 发、空仓 0 发仍逐发）。

### 5.59 制造技能 / 成功率 / 丧尸（v1.92）

**制造技能**

- 新技能 `crafting`（制造），数据在 `data/skills/crafting.tres`
- 配方新增：
  - `required_crafting_level`：制造技能最低等级
  - `base_success_chance`：刚达到最低等级时的成功率
  - `success_chance_per_level`：每高一级增加的成功率
- 武器/配件：对应武器标签技能 + 制造技能；医疗：医疗技能 + 制造技能
- 有效等级取两者较低值，双门槛都达标才能制造
- 成功率 = 基础 + (有效等级 - 最低等级) × 每级加成；100% 门槛不在 UI 显示
- 失败也消耗材料；成功/失败都给制造经验（直接写入 Profile，基地没有 SkillSystem 节点）
- 现有高门槛：手术包制造2/60%、穿甲弹制造3/35%~40%、EMP 3/30%
- 特殊弹战利品大幅减少：高级池 AP 从 10–20 发降到 4–8 发、权重降低

**丧尸**

- `data/enemies/zombie_scav.tres`：人形近战、生物体、无枪、无弹药掉落
- 沿用现有 Marine 立绘，绿色调
- 掉落只含废金属/绷带，不提供子弹
- 已加入灰盒图阵容和默认阵容；敌人图鉴自动展示

**地图命名**

- 三张图定为 **行政区 / 军事区 / 医疗区**
- `min_level` 默认 1，由你自己设置门槛
- 规划文档已同步：`docs/经济与区域开发规划.md`

测试：`CraftingSkillRunner` 33 项（制造技能、双门槛、成功率、经验、特殊弹、丧尸不产弹药、材料/配方引用完整性）。

### 5.60 材料 / 工具 / 配方内容扩充（v1.93）

**材料（17 种新）**

```text
碎布 / 聚合物 / 橡胶 / 铜线 / 电子元件 / 化学品 / 火药
铅 / 黄铜 / 钢板 / 弹簧 / 枪管毛坯 / 光学镜片
医疗耗材 / 生物样本 / 稀有合金 / 诱变剂
```

**工具（6 种新，共 12 种）**

- 高级枪匠工具（gunsmithing 2 / precision 2）
- 高级医疗工具（medical 2 / surgery 2）
- 装填台（reloading 2 / cutting 1）
- 化学台（chemistry 2 / cutting 1）
- 电子工作台（electronics 2 / cutting 1）
- 手术台（medical 3 / surgery 3）

**配方（42 个物品配方 + 4 个配件配方）**

- 材料链：废料 → 钢板/铜线/铅 → 黄铜/弹簧/枪管毛坯
- 化学品 → 火药/聚合物/橡胶 → 标准弹
- 电子件 → 红点/4 倍镜/电子工作台
- 医疗耗材 → 绷带/止血带/急救针/医疗包/手术包
- 工具链：基础工具 → 精密切割/高级枪匠/高级医疗 → 手术台
- 配件：红点、前握把、消音器、4 倍镜
- 护甲：轻型防弹衣

**门槛**

- 标准弹/基础药：主技能 1 + 制造 1，成功率 100%
- 中级材料/工具/医疗：制造 2，成功率 70%–100%
- 高级材料/配件/手术台：制造 3，成功率 40%–60%
- 所有配方保持即时、一次一件、材料替代组、工具槽对号入座

测试：`CraftingSkillRunner` 33 项（含材料/工具注册、配方引用完整性、标准弹可制造、电子工具品质）。

### 5.61 盒子炮 / 7.62×25mm / 文档整理（v1.94）

- 新武器 `data/weapons/pistol_box_canno.tres`：短枪槽、10 发、半自动、使用 `7.62x25` 口径
- 新弹药 `data/items/ammo/ammo_762x25.tres`：默认弹、伤害 13、穿甲略高；黄铜+火药+铅配方，20 发/次
- SpriteFrames 目前只有 `idle`；没有 reload/aim 动画时，换弹走“移出屏幕”兜底
- 军需官新增盒子炮与 7.62×25 货架条目
- 修复替换当前手中武器时 `_switch_to(-1)` 无效的问题；现在会先清空再重新初始化
- 操作类文档统一收进 `docs/操作指南/`；日志、设计讨论、规划、素材/授权文档留在 `docs/`

测试：`PistolBoxRunner` 12 项（含 screen_offset）。


### 5.62 武器屏幕位置与文档分层（v1.95）

- `WeaponData.screen_offset: Vector2`：单把武器在屏幕上的像素偏移（正 y 向下）
- `WeaponView.set_weapon_frames(..., screen_offset)` 统一应用；换弹隐藏结束回到偏移后的基准位置
- HUD/WeaponSprite 的 scale、WeaponSway.aim_offset 仍是全局表现，改它们会影响所有武器
- 文档重新分层：`docs/操作指南/` 只放“怎么加/怎么调”的短指南；`docs/开发参考/` 放功能细节；日志/规划留 `docs/`
- 新增操作指南：新增武器、武器数值与屏幕位置、新增物品与配方、新增敌人、新增地图与掉落、新增配件与医疗、调试与测试

测试：`PistolBoxRunner` 14 项。

### 5.63 旧地图清理与可维护性第一阶段（v1.96）

- 删除 `data/maps/tb_1.tres`、`tools/build_map1.gd`、`tools/make_map1_scene.gd`、`tools/check_enemies.gd`
- 清理主文档 5.54、FuncGodot 3.1、地图指南/天空盒里的 `1.map` / `map_1` 旧引用
- 删除 `weapon_controller` 里“耐久已关闭”的过期注释
- `HealthComponent.get_limb_penalties()` 按黑肢状态缓存，热路径不再每帧 new Dictionary
- `WeaponController` 缓存 `player`；`HUD` 缓存 `player` / `raid_session` / `extraction_zone`
- 修复音乐测试的随机阵容依赖：没有带枪敌人时兜底生成 `ranged_scav_rifle`
- 重构计划：`docs/开发参考/可维护性重构计划.md`

测试：全量 49 套件 / 1121 项（v1.96 时）。

### 5.64 武器详情共用统计行（v1.97）

- 新增 `scripts/ui/weapon_stat_formatter.gd`
- `item_info_panel` 和 `weapon_info_panel` 共用核心行：口径、弹匣、当前弹匣、耐久、耐久散布、射速、换弹、射击模式、散布、单发伤害、后坐力、人机功效
- 两个面板保留各自特有内容：物品面板保留弹丸数/弹速/后坐力上限/改装接口；武器面板保留弹种/瞄准 FOV/改装后弹匣
- `weapon_info_runner` 增加 7 项共用行断言
- 可维护性阶段 2.1 完成；下一步 2.2 面板基类

测试：`WeaponInfoRunner` 19 项；全量 49 套件 / 1128 项。

### 5.65 信息面板基类（v1.98）

- 新增 `scripts/ui/info_panel_base.gd`
- `item_info_panel` / `weapon_info_panel` / `merchant_panel` 改为继承 `InfoPanelBase`
- 统一：
  - 关闭按钮接线
  - Esc 关闭 / `UiState` 出栈
  - `_clear_children()` 清空容器
- 各面板只保留自己的标题、内容和数据逻辑

测试：`UI` / `WeaponInfo` / `WeaponAmmo` / `NPC` / `Item` / `InventoryUI` / `Drag` 全部通过；全量 49 套件 / 1128 项。

### 5.66 阶段 3.1a：武器纯逻辑服务（v1.99）

从 `weapon_controller.gd` 抽出：

- `scripts/entities/weapon_ammo_service.gd`
  - 弹种选择 / 兼容弹种 / 备弹统计 / 换弹种
- `scripts/entities/weapon_reload_service.gd`
  - 换弹总时间、两段拆时、逐发判定、逐发步长

`weapon_controller` 只保留场景节点/输入/槽位/换弹流程编排；纯计算可单独测试，不再和 UI 节点绑死。

测试：`reload` / `reload_bar` / `per_round` / `shotgun` / `weapon_ammo` / `pistol_box` 全部通过；全量 49 套件 / 1128 项。

### 5.67 阶段 3.1b：逐发装填节点组件（v2.00）

- 新增 `scripts/entities/weapon_per_round_control.gd`（`WeaponPerRoundControl`）
- 逐发装填的计时、装一发、备弹检查、切枪取消、进度字典全部迁移到组件
- `weapon_controller` 只保留 `_start_per_round_reload` / `_cancel_per_round_reload` / `is_per_round_reloading` 包装
- `get_reload_progress()` 的 per-round 分支直接读组件进度
- `weapon_controller.gd` 从 1146 行降到约 1074 行

测试：`per_round` / `reload` / `reload_bar` / `shotgun` / `weapon_ammo` 全过；全量 49 套件 / 1128 项。

### 5.68 阶段 3.1c：普通/两段式换弹节点组件（v2.01）

- 新增 `scripts/entities/weapon_reload_control.gd`（`WeaponReloadControl`）
- 普通换弹/两段式换弹的启动、stage 切换、切枪保存/恢复、pending 补弹、完成结算迁移到组件
- `weapon_controller` 只保留 `_start_two_stage_reload` / `_start_reload_stage_two` / `_resume_two_stage_reload` / `_stash_reload_stage` / `_apply_pending_reload` / `_clear_pending_reload` / `_finish_reload` 包装
- `weapon_controller.gd` 从 1074 行降到约 1011 行
- 开火流程仍留在控制器，下一步 3.1d

测试：`reload` / `reload_bar` / `per_round` / `shotgun` / `weapon_ammo` / `pistol_box` 全过；全量 49 套件 / 1128 项。

### 5.69 阶段 3.1d：开火节点组件（v2.02）

- 新增 `scripts/entities/weapon_fire_control.gd`（`WeaponFireControl`）
- 开火、近战扇形、弹丸生成、后坐力、抛壳、栓动延迟、武器标签经验迁移到组件
- `weapon_controller` 只保留 `_try_fire` / `_melee_attack` / `_apply_recoil` / `_spawn_projectile` 包装
- `weapon_controller.gd` 从约 1011 行降到约 850 行

阶段 3.1 完成：武器控制器现在只负责槽位、切枪、输入分发和对外查询。

测试：`feel` / `fire_mode` / `shotgun` / `melee` / `damage_durability` / `tag` / `pistol_box` 全过；全量 49 套件 / 1128 项。

### 5.70 阶段 3.2：背包信息页拆分（v2.03）

- 新增 `scripts/ui/inventory_info_tabs.gd`（`InventoryInfoTabs`）
- 健康页、技能页、身体改造页、日志页的构建逻辑从 `inventory_panel.gd` 迁出
- `inventory_panel` 只保留 `_refresh_health` / `_refresh_skills` / `_refresh_mods` / `_refresh_log` 包装
- `inventory_panel.gd` 从 1376 行降到约 1292 行

测试：`inventory_ui` / `drag` / `character` / `ui` 全过；全量 49 套件 / 1128 项。

### 5.71 阶段 3.2b：背包容器页拆分（v2.04）

- 新增 `scripts/ui/inventory_container_tab.gd`（`InventoryContainerTab`）
- 背包列表、容器 Tab、当前容器物品列表、容量/负重文本、从容器取出逻辑迁出
- `inventory_panel` 只保留 `_refresh_list` / `_active_items` / `_refresh_container_tabs` / `_select_container` / `_take_out_from_container` 包装
- `inventory_panel.gd` 从 1292 行降到约 1210 行

测试：`inventory_ui` / `drag` / `character` / `ui` / `item` 全过；全量 49 套件 / 1128 项。

### 5.72 阶段 3.2c：装备槽拆分（v2.05）

- 新增 `scripts/ui/inventory_equipment_tab.gd`（`InventoryEquipmentTab`）
- 4 个武器槽 + 装备栏槽位的构建、信号接线、栈/热键/阻挡状态刷新迁出
- `inventory_panel` 只保留 `_build_slots` / `_refresh_equipment` 包装
- `inventory_panel.gd` 从约 1210 行降到约 1170 行

测试：`inventory_ui` / `drag` / `character` / `ui` / `equipment_layers` 全过；全量 49 套件 / 1128 项。

### 5.73 阶段 3.2d：装备动作拆分（v2.06）

- 新增 `scripts/ui/inventory_equip_actions.gd`（`InventoryEquipActions`）
- 装备武器到指定槽、双击装备、卸下护甲、武器槽互换、拖到背包、拖到武器/护甲槽动作迁出
- `inventory_panel` 只保留 `_equip_weapon_at_slot` / `_swap_weapon_slots` / `_equip_from_backpack_index` / `_unequip_gear` / 拖放回调包装
- `inventory_panel.gd` 从约 1210 行降到约 1044 行

测试：`inventory_ui` / `drag` / `equipment_layers` / `character` / `ui` 全过；全量 49 套件 / 1128 项。

### 5.74 阶段 3.2e：背包弹药/消耗品动作拆分（v2.07）

- 新增 `scripts/ui/inventory_ammo_actions.gd`（`InventoryAmmoActions`）
  - 弹种选择、弹匣装填/退出、拖拽弹药装填、备弹统计
- 新增 `scripts/ui/inventory_use_actions.gd`（`InventoryUseActions`）
  - 消耗品治疗、解除状态、手术恢复黑肢
- `inventory_panel` 只保留对应包装方法
- `inventory_panel.gd` 从约 1044 行降到约 773 行

测试：`weapon_ammo` / `inventory_ui` / `drag` / `item` / `ui` / `equipment_layers` 全过；全量 49 套件 / 1128 项。

### 5.75 阶段 3.2f：背包浮层/菜单拆分（v2.08）

- 新增 `scripts/ui/inventory_info_overlay.gd`（`InventoryInfoOverlay`）
  - 技能/改造/日志二级浮层、标题、关闭按钮、页面构建
- 新增 `scripts/ui/inventory_menu_actions.gd`（`InventoryMenuActions`）
  - 背包右键菜单、武器槽右键菜单、快捷绑定、热键菜单、动作分发
- `inventory_panel.gd` 从约 773 行降到约 566 行
- 阶段 3.2 完成：父面板只负责布局、Tab 切换、信号接线和共享状态

测试：`inventory_ui` / `item` / `drag` / `ui` 全过；全量 49 套件 / 1128 项。

### 5.76 阶段 3.3a：基地仓库/背包视图拆分（v2.09）

- 新增 `scripts/base/base_stash_view.gd`（`BaseStashView`）
- 仓库/背包列表、分类条、行构建、容量/负重文本迁出
- `base_screen` 只保留 `_refresh_stash` / `_refresh_backpack` / `_build_item_filters` / `_add_row` / `_clear_rows` 包装
- `base_screen.gd` 从 1198 行降到约 1144 行

测试：`character` / `recovery` / `mod_drag` / `npc` 全过；全量 49 套件 / 1128 项。

### 5.77 阶段 3.3b：基地装备视图拆分（v2.10）

- 新增 `scripts/base/base_equipment_view.gd`（`BaseEquipmentView`）
- 武器槽刷新、部位卡片构建、装备层排序/遮挡/负重显示迁出
- `base_screen` 只保留 `_refresh_slots` / `_build_gear_slots` / `_refresh_gear` 和层回调包装
- `base_screen.gd` 从约 1144 行降到约 1091 行

测试：`character` / `recovery` / `mod_drag` / `npc` 全过；全量 49 套件 / 1128 项。

### 5.78 阶段 3.3c：基地地图/存档/导航拆分（v2.11）

- 新增 `scripts/base/base_map_launch.gd`：地图列表、解锁、地图信息、出击
- 新增 `scripts/base/base_save_slots.gd`：保存/读取栏位
- 新增 `scripts/base/base_navigation.gd`：设施入口、商人、设置、退出
- `base_screen` 只保留对应包装
- `base_screen.gd` 从约 1091 行降到约 1004 行

测试：`character` / `recovery` / `mod_drag` / `npc` 全过；全量 49 套件 / 1128 项。

### 5.79 阶段 3.3d：基地装备/丢弃/容器动作拆分（v2.12）

- 新增 `scripts/base/base_equipment_actions.gd`（`BaseEquipmentActions`）
  - 装备/卸下、武器槽分配与交换、拖拽落点、右键丢弃
- 新增 `scripts/base/base_container_actions.gd`（`BaseContainerActions`）
  - 穿着容器取出/放入、容器菜单与源物品定位
- `base_screen` 只保留信号/动作包装，行数 1222 → 928
- 顺带修复：取出容器与放入容器原本共用一个 `PopupMenu`，先创建哪个就只接哪个处理函数；现在拆成 `_container_menu` / `_store_menu`

测试：`character` / `recovery` / `mod_drag` / `npc` 全过；全量 49 套件 / 1128 项。

### 5.80 阶段 4：数据层缓存（v2.13）

- `ContentRegistry`：物品/敌人/地图/NPC/掉落表/装备布局/技能/身体改造的排序结果缓存；`register_item` / `register_content` 按类型置脏；返回副本，调用方排序不会污染缓存
- `EquipmentComponent.get_armor_for_part()`：按部位缓存；换装、受伤掉耐久、读档、`clear()` 时清空
- `AttachmentService`：新增 `_stats()` 一次算完标签/人机工效/散布/后坐力/射速/射击模式/弹匣/FOV/重量，按 `(weapon 实例, 配件列表, 射击模式)` 缓存；`install` / `uninstall` 清空，`clear_cache()` 供 Mod 使用
- 配件缓存上限 256 条，超出整体清空，避免无限增长

测试：`spread` / `mod_drag` / `weapon_info` / `item` / `crafting_workbench` / `equipment_layers` / `armor_auto` / `npc` / `category` / `enemy_body_plan` / `fire_mode` 全过；全量 49 套件 / 1128 项。

### 5.81 阶段 6：测试保障（v2.14）

- 新增 `perf_runner`（性能烟测，已并入全量套件）：进图后移动 + 每帧开火 300 帧，统计平均/P95/最长帧耗时、对象增长、静置泄漏、孤儿节点；阈值放宽，只拦明显退化
- 新增 `ui_snapshot_runner` + `run_ui_snapshots.ps1`：工作台 / HUD / 背包各截一张，缩到 320×180 和基线比像素；首次运行写基线，变化超过 1.5% 失败；`-Update` 重生基线
- UI 快照必须窗口模式运行（headless 没有渲染结果），基线存在 `user://ui_snapshots`
- 大脚本拆分后的原有套件继续全过

测试：全量 50 套件 / 1137 项通过；UI 快照 3 项 0.00% 差异。

### 5.82 子弹命中音效与呼啸（v2.15）

- 命中音效不放粒子：`Projectile._on_hit` 按命中目标选硬表面/血肉，在命中点生成一次性 `AudioStreamPlayer3D`（同时最多 24 个）；粒子仍由 `impact.tscn` 负责
- `AmmoData` 新增 `impact_sound` / `impact_flesh_sound`，留空走默认 `impact_hard.wav` / `impact_flesh.wav`（自制合成，CC0）
- 呼啸沿用 `AmmoData.whiz_sound` + `Projectile/WhizSound`：敌人子弹靠近玩家 3m 内播一次并随机音高；玩家自己的子弹不播
- 新增套件 `impact_sound`（10 项）

测试：全量 51 套件 / 1147 项。

### 5.83 项目结构清理与 BGM 压缩（v2.16）

- 删除根目录 13 个旧引擎 `.dat`、空 `data/loot_tables/`、无引用 `scenes/maps/外围.tscn`、`materials/` 与只被它引用的贴图
- 长 BGM 转 OGG（ffmpeg + libvorbis q5）：两首 Moonlight 与 menu_theme；`audio/` 从 146.9 MB 降到 18.8 MB，工作区（不含 `.git/.godot`）从约 155 MB 降到 25.9 MB
- `MusicManager` 现在也会给 `AudioStreamOggVorbis` / `AudioStreamMP3` 设置 `loop`，不再只处理 WAV
- `data/items` 拆分 `ammo/`、`tools/` 子目录并同步所有路径引用；地图模板移到 `scenes/maps/templates/`
- 文档：刷新主文档目录树、开发参考索引，新增 `docs/README.md` 与 `tests/README.md`（外部测试依赖说明）

测试：全量 51 套件 / 1148 项。

### 5.84 第一张地图集成 / 可交互门（v2.17）

- 新增 `scenes/maps/first_map.tscn`：`FuncGodotMap` 指向 `maps/1.map`，当前地图几何已烘焙进场景（`Map/FuncGodotMap/entity_0_worldspawn`），带玩家、8 个刷怪点、4 个物资刷新点、2 个物资箱、2 扇门、撤离点、导航与 RaidUI/RaidSession
- 更新 `.map` 后：选中 `FuncGodotMap` → **Clear Map → Build Map** → 保存场景；`scripts/map/first_map_bootstrap.gd` 仅在场景没有几何时运行时兜底构建
- 新增 `scenes/world/door.tscn` + `scripts/world/door.gd`：`AnimatableBody3D` 滑动门，E 开关，碰撞层 20（World + Interactable），有交互提示
- `Player._handle_interact()` 支持通用 `interact()` 接口，门/后续可交互物不用改玩家代码
- `data/maps/first_map.tres` 注册为 `map_z_first`（排在灰盒之后，避免抢默认地图）
- TrenchBroom 只负责几何；玩家/敌人/物资/门都在 Godot 地图场景里摆

测试：全量 51 套件 / 1148 项。

### 5.85 三棱军刺正式近战武器（v2.18）

- 临时 `melee_test_blade` 改为正式 `melee_sanleng`：`data/weapons/melee_sanleng.tres`
- 绑定 `sprites/weapons/三棱军刺/` 的 `idle` + 3 帧 `attack`，生成 `data/weapons/frames/melee_sanleng_frames.tres`（`fire` 动画）
- `screen_scale = 0.5`、`screen_offset = (0, -90)`，按 732×512 贴图调整第一人称位置
- 挥砍音效 `audio/sfx/knife_swing.wav`，来源 OpenGameArt《Swishes Sound Pack》（artisticdude，CC0）
- `WeaponFireControl.melee_attack()` 现在会播放 `WeaponData.shoot_sound`
- 新游戏默认 3 号槽、F1 调试面板、`game_state`/测试都已切到 `melee_sanleng`

测试：全量 51 套件 / 1148 项。

---

## 6. 核心数据类

| 类 | 关键字段 |
|---|---|
| `ItemData` | id, display_name, description, icon, volume, weight, max_stack, base_value, item_type, caliber, craft_recipe |
| `WeaponData` | FireMode, has_special_fire_mode, can_toggle_single_auto, can_toggle_single_double, weapon_class, fire_rate, max_ammo, reload_time, auto_fire, spread_angle, projectile_visual, two_stage_reload, per_round_reload, per_round_load_time, bulk_reload_below, max_durability, durability_loss_per_shot, durability_accuracy_threshold, durability_max_spread_multiplier, 卡壳占位, projectile_scene, sprite_frames, 音效, 后坐力, ergonomics, mod_slots, tags, aim_fov, aim_transition_speed, aim_animation, aim_spread_multiplier, screen_offset, screen_scale, sprite_offset, 近战参数 |
| `WeaponState` | fire_mode, magazine_ammo, loaded_ammo_id, preferred_ammo_id, current_durability, reload_stage, installed_attachments, attachment_parents, hotkey, custom_name |
| `ItemStack` | item, count, weapon_state, durability, contents（容器内物品） |
| `GearData` | gear_slot, armor_value, armor_profile, max_durability, durability_loss_mult, status_resistance, covered_slots, covers, layer, encumbrance, encumbrance_profile, warmth, storage_volume, storage_max_weight, storage_accepts |
| `AttachmentData` | slot_id, tags, granted_tags, adapter_slot_id, adapter_allowed_tags, weapon_overlay, visuals, fire_mode_override, 属性修正（ergonomics_delta / spread_delta / spread_mult / recoil / weight / mag / fire_rate）, aim_fov_override（倍镜）, requires_workbench, required_skill_id/level, required_items |
| `AttachmentVisualData` | weapon_id, frames, texture, offset, scale, rotation, z_index, behind, hide_on_animations, aim_animation |
| `BodyModifierData` | id, display_name, description, category, part_id, health_bonus, damage_multiplier, tags, replace_limb, limb_type, install_risk, status_resistance, requires_medical_terminal, required_skill_id/level, required_items |
| `DifficultySettings` | preset, loot_multiplier, enemy_accuracy_multiplier, enemy_aim_time_multiplier, modification_failure_multiplier, permanent_loss_recovery_multiplier |
| `AmmoData` | damage, pellets_per_shot, is_default, damage_vs_biological, damage_vs_mechanical, damage_vs_armor, bleed/burn/poison/emp 效果, projectile_speed, gravity, whiz_sound |
| `ConsumableData` | heal_amount, use_time, restore_blacked_parts, cure_bleed/burn/poison/emp |
| `CraftIngredientData` | item_id, count |
| `CraftRecipeData` | required_skill_id, required_skill_level, required_crafting_level, base_success_chance, success_chance_per_level, requires_known_recipe, ingredients, station_tier, required_qualities, craft_time, batch_max, output_count, disassemble_yield |
| `ToolData` | tool_type（CRAFTING/GUNSMITHING/MEDICAL）, qualities |
| `Profile` | stash, equipped_weapons[4], backpack, equipment, skills, body_modifications, known_recipes, workbench_tools, workbench_tier, medical_tool, npc_affinity, unlocked_maps, currency, death_drop_mode, stats, quick_items[10] |
| `EquipmentSlotData` | id, display_name, kind（WEAPON_LONG/WEAPON_SIDEARM/GEAR/CYBERWARE）, gear_slot, order |
| `EnemyData` | body_plan, is_biological, hover_height, body_radius, body_height, body_offset_y, id, display_name, max_health, behavior, squad_id, tactics, 感知/攻击/巡逻, 装备, 掉落, sprite, sprite_modulate, sprite_height, hide_mesh |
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
| 弹药 | `data/items/ammo/ammo_*.tres` | `AmmoData`，生物/机械/护甲伤害系数 |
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

### 8.1 套件（51 个，1148 项）

| 套件 | 通过 |
|---|---|
| 集成 | 82 |
| 手感 | 27 |
| 敌人 | 30 |
| P9 | 21 |
| 非人形/非生物 | 19 |
| NPC | 28 |
| 射击模式 | 17 |
| 物品 | 28 |
| 标签 | 23 |
| 换弹 | 34 |
| 界面 | 35 |
| 恢复 | 7 |
| 音乐 | 24 |
| 拖拽 | 10 |
| 武器 UI | 30 |
| Tab 界面/快捷栏 | 34 |
| 近战 | 18 |
| 互动 | 11 |
| 配件图层 | 9 |
| 生命装备 | 28 |
| 角色档案 | 23 |
| 医疗终端 | 28 |
| 黑肢/手术 | 11 |
| 制造/工作台 | 39 |
| 武器改名 | 13 |
| 制造技能 | 33 |
| 护甲耐久/连发覆盖 | 10 |
| 盒子炮 | 14 |
| 敌人战术 | 4 |
| AI 导演/测试场 | 7 |
| 敌人命中盒 | 8 |
| 难度/肢体/弹药类型 | 19 |
| 伤害控制器/武器耐久 | 27 |
| 物资刷新/容器 | 11 |
| 武器详情/转接口 | 19 |
| 霰弹枪/多弹丸 | 25 |
| 换弹读条/两段式 | 25 |
| 逐发装填 | 26 |
| 穿着与容器 | 30 |
| 奔跑/体力 | 24 |
| 右键瞄准 | 15 |
| 按键自定义 | 16 |
| 改枪拖拽 | 31 |
| 散布与配件 | 14 |
| 口径命名 | 14 |
| 物品分类 | 30 |
| 下蹲/调试 | 46 |
| 装备分层 | 37 |
| 换弹隐藏 | 15 |
| 性能烟测 | 9 |
| 命中音效 | 10 |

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

### 8.3 性能与 UI 快照

```powershell
# 全量（含 perf_runner 性能烟测）
_tools\run_all_suites.ps1
_tools\run_all_suites.ps1 -Only perf

# UI 截图对比（窗口模式，不能用 --headless）
_tools\run_ui_snapshots.ps1           # 和基线比
_tools\run_ui_snapshots.ps1 -Update   # 改完 UI 确认无误后重生基线
```

- 基线/截图在 `%APPDATA%\Godot\app_userdata\doomlike_devtest\ui_snapshots\`
- 工作台 / HUD / 背包各一张；缩到 320×180 后比较，变化像素超过 1.5% 判失败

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
34. **改完 `UiSkin.build_theme()` 要重新生成 `ui/game_theme.tres`**（`tools/make_ui_theme.gd`），否则运行观感不变。
35. **别用 Windows PowerShell 5.1 的 `Set-Content -Encoding utf8` 改 `project.godot`**：会写 UTF-8 BOM，项目管理器会提示「没有指定 Godot 版本」并要求转换；用 `[System.IO.File]::WriteAllText(path, text, UTF8Encoding($false))` 或编辑器改。BOM 在该文件上还会让 `config/features` 读不到。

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
| 身体部位/护甲/装备覆盖 | `docs/开发参考/部位生命与装备覆盖.md` |
| 操作指南索引 | `docs/操作指南/README.md` |
| 精灵图美术流程 | `docs/操作指南/精灵图美术生产流程.md` |
| Blender 武器精灵渲染 | `docs/操作指南/Blender武器精灵渲染.md` |
| TrenchBroom 中文速查 | `docs/操作指南/TrenchBroom中文速查.md` |
| 黑肢后果/手术 | `docs/开发参考/黑肢后果与手术.md` |
| 可维护性重构计划 | `docs/开发参考/可维护性重构计划.md` |
| weapon_controller 拆分方案 | `docs/开发参考/weapon_controller拆分方案.md` |
| 身体改造与医疗终端 | `docs/开发参考/身体改造与医疗终端.md` |
| 制造台/改枪台 | `docs/开发参考/制造台与改枪台.md` |
| 武器改名/详情 | `docs/开发参考/武器改名与详情.md` |
| 盒子炮 / 7.62×25mm | `docs/操作指南/盒子炮与7.62x25.md` |
| 武器详情/转接口 | `docs/开发参考/武器详情与转接口.md` |
| 武器屏幕位置/数值 | `docs/操作指南/武器数值与屏幕位置.md` |
| 投射物外观 | `docs/开发参考/投射物外观.md` |
| 换弹动画/读条 | `docs/开发参考/武器标签、技能与换弹动画.md` |
| 逐发装填 | `docs/开发参考/逐发装填.md` |
| 穿着与容器（CDDA） | `docs/开发参考/穿着与容器.md` |
| 奔跑与体力 | `docs/开发参考/奔跑与体力.md` |
| 右键瞄准/缩放 | `docs/开发参考/右键瞄准与缩放.md` |
| 武器散布/配件修正 | `docs/开发参考/武器散布与配件.md` |
| 物品分类/排序 | `docs/开发参考/物品分类与排序.md` |
| UI 主题/美化 | `docs/开发参考/UI主题与界面美化.md` |
| FuncGodot/TrenchBroom | `docs/开发参考/FuncGodot与TrenchBroom.md` |
| 下蹲/测试开关 | `docs/开发参考/下蹲与测试开关.md` |
| 装备栏分层 UI | `docs/开发参考/装备栏分层UI.md` |
| 制造功能研究（CDDA） | `docs/制造功能改进研究-CDDA.md` |
| 按键自定义/瞄准方式 | `docs/开发参考/按键自定义与瞄准方式.md` |
| 经济/区域/制造规划 | `docs/经济与区域开发规划.md` |
| 技能升级提示 | `docs/开发参考/技能升级提示.md` |
| 制造内容清单 | `docs/制造内容清单.md` |
| 霰弹枪/多发弹丸 | `docs/开发参考/霰弹枪与多弹丸.md` |
| 太空天空盒 | `docs/开发参考/太空天空盒.md` |
| 素材来源/授权 | `docs/素材来源与授权.md` |
| Tab 界面/快捷栏 | `docs/开发参考/Tab界面与快捷栏.md` |
| 弹种切换 | `docs/开发参考/弹种切换.md` |
| 伤害控制器/武器耐久 | `docs/开发参考/伤害控制器与武器耐久.md` |
| 物资刷新点/容器 | `docs/开发参考/物资刷新点与容器.md` |
| 护甲耐久/连发覆盖 | `docs/开发参考/护甲耐久与连发覆盖.md` |
| 角色档案 | `docs/开发参考/角色档案.md` |
| 物品/武器/TRES制作 | `docs/开发参考/物品与武器TRES.md` |
| 配件/2D图层 | `docs/开发参考/配件与2D图层.md` |
| 敌人战术 | `docs/开发参考/敌人AI战术.md` |
| AI 导演/测试场 | `docs/开发参考/AI导演与战术测试场.md` |
| 敌人命中盒 | `docs/开发参考/敌人命中盒.md` |
| 难度/机械肢体/弹药类型 | `docs/开发参考/难度与肢体弹药.md` |
| 非人形/非生物敌人 | `docs/开发参考/非人形与非生物敌人.md` |
| 残废/变异占位 | `docs/残废与变异占位.md` |
| 射击模式 / B 键 | `docs/开发参考/射击模式与B键.md` |
| 设计讨论：制造/改造/变异 | `docs/设计讨论-制造改造变异.md` |
| 设计讨论：内容/三区域 | `docs/设计讨论-内容与三区域.md` |
| AI 美术工具 | `docs/AI美术工具清单.md` |
| 武器标签/技能/换弹 | `docs/开发参考/武器标签、技能与换弹动画.md` |
| 武器快捷键/近战 | `docs/开发参考/武器快捷键与近战.md` |
| 物品/拖拽/医疗 | `docs/开发参考/物品右键菜单与消耗品.md`、`docs/开发参考/物品拖拽.md` |
| 地图制作 | `docs/开发参考/地图制作指南.md` |
| 导出 | `docs/开发参考/导出地图与资源.md` |
| 音乐/音效 | `docs/开发参考/音乐播放器与战斗音乐.md`、`docs/音效来源与许可.md` |
| NPC/经济 | `docs/开发参考/NPC商人与好感度.md`、`docs/开发参考/经济与商店.md` |
| 内容注册/Mod | `docs/ContentRegistry 与命名空间.md`、`docs/Mod 支持规划.md` |
| 互动 | `docs/开发参考/互动提示与多物体选择.md` |
| 存档/主菜单 | `docs/开发参考/主菜单与存档.md` |

---

文档版本：v2.18
最后更新：2026-11-24，三棱军刺正式近战武器。

