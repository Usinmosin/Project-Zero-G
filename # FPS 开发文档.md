# Project: Zero-G · 开发文档 v2.25

最后更新：2026-11-28（文档校对：工具架 v2 / 区域表 / ItemType / Profile 字段）
项目路径：`D:\doomlike\Project Zero-G`  
引擎：Godot 4.7.2（Forward+ / Jolt / Windows）

> 本文件只保留当前架构、可玩系统、数据接口、测试和关键坑。
> 版本流水账已删除；历史细节查 git。详细系统说明见 `docs/开发参考/`。

---

## 1. 快速接手

### 1.1 定位

3D 第一人称搜打撤：

```text
主菜单 → 基地整备 → 出击 → 战斗/搜刮 → 撤离带出
                                  └→ 阵亡/超时：按 death_drop_mode 处理
```

设计原则：数据（Resource）/逻辑（Node/Service）/表现（Scene/UI）分离；跨场景用 `EventBus`；新内容优先 `.tres`，不改注册代码。

### 1.2 关键路径

| 用途 | 路径 |
|---|---|
| 主菜单 | `scenes/ui/main_menu.tscn` |
| 基地 | `scenes/base.tscn` |
| 灰盒关卡 / 默认主场景 | `scenes/main.tscn` |
| 生活区（新手图） | `scenes/maps/life_1.tscn` + `data/maps/life_1.tres` |
| 仓库区（中等图） | `scenes/maps/depot_1.tscn` + `data/maps/depot_1.tres` |
| 武装区占位 | `scenes/maps/templates/map_1.tscn` |
| 玩家 / 敌人 | `scenes/entities/player.tscn` / `enemy.tscn` |
| 导出 preset | `Project-Zero-G` → `../Project-Zero-G.exe` |
| 正式 user 数据 | `%APPDATA%\Godot\app_userdata\Project- Zero-G` |

### 1.3 Autoload 顺序

```text
1 EventBus
2 GameLog
3 Settings
4 SaveSystem
5 ContentRegistry
6 GameState
7 TurnService        ← 回合/区域/回合效果/保险；依赖 GameState
8 SceneManager
9 MusicManager
10 CombatDirector
11 Economy
12 ItemUI
13 UiState
```

`LootService` / `GunfireService` / `AttachmentService` / `InsuranceService` 是 `class_name` 服务，不是 Autoload。

### 1.4 测试

**58 套件 / 1324 项，全部通过**。运行方式与套件列表见第 8 节。

---

## 2. 当前完成状态

| 模块 | 状态 | 要点 |
|---|---|---|
| 移动/射击/换弹 | ✅ | 摄像机、后坐力、摆动、弹道、弹匣/备弹、两段式/逐发装填 |
| 武器/改装 | ✅ | 4 槽；配件槽位/标签/转接口/2D 图层；改枪拖拽；命中音效/呼啸、可配置弹孔 |
| 投掷物 | ✅ | 67式破片 / 高爆 / EMP；数字键拿起、左键投掷、HUD 数量；引信、弹跳、破片射线、EMP 瘫痪；数据驱动 `.tres` |
| 生命/改造 | ✅ | 7 部位、黑肢、手术、护甲覆盖、身体改造、术后虚弱 |
| 敌人/AI | ✅ | 近战/远程、感知/巡逻/搜索、战术小队、AI 导演、人形/四足/无人机/炮塔、A+C 贴图血雾/血斑 + 女声惨叫 |
| 搜刮/互动 | ✅ | E 提示、多目标滚轮、尸体/容器/地面掉落 |
| 门/门禁 | ✅ | 滑动门 + 通用 `AccessGate`（门禁卡/总等级/剧情旗标，可消耗），白模 spec 写 `kind: "gate"` |
| 基地/经济 | ✅ | 仓库/背包/装备/商人/工作台/医疗终端/改枪/地图/存档 |
| 商人对话 | ✅ | 数据驱动对话树、好感门槛、一次性旗标、effects；三个商人 |
| 任务 | ✅ | 数据驱动任务、事件进度、奖励领取；基地/Tab 任务入口 |
| 技能 | ✅ | 10 级每级数值；Lv4 基线；武器多技能叠加（基础1.0/改装0.5）；后坐力/散布/摆动/开镜/换弹/耐久/近战 |
| 制造 | ✅ | 工具架（不限格/标签过滤）、单件工具/套件、技能/材料/工作台门槛、成功率、拆解、即时完成 |
| 材料 | ✅ | 16 种新原料、材料组替代、同物品多配方变体；拆解暂固定返还 |
| 回合/保险 | ✅ | 回合推进、区域补给/警戒、等待、术后虚弱、死亡掉落、武器保险 |
| HUD/UI | ✅ | 塔科夫式健康人形图、快捷栏 3 档显示、负重数值、UI 主题 |
| 天空盒 | ✅ | NASA 哈勃火星圆盘贴图，全地图共用 `space_sky.tres` |
| 光照 | ✅ | 全图共享 `data/environment/raid_env.tres`：环境光 0.16 + 强光池 + 泛光 + 深雾；开火枪口点光瞬间照亮近处 |
| 存档 | ✅ | 3 栏位，Profile + CampaignState 分开保存，自动 `.bak` |
| 测试 | ✅ | 58 套件 / 1324 项 |

---

## 3. 目录

```text
scenes/   main.tscn / base.tscn / entities / loot / maps / ui / world / effects / items
scripts/  base / data / entities / effects / map / raid / services / ui / world
data/     items(ammo,tools,throwables) / weapons / attachments / body_modifications /
          equipment / enemies / maps / npcs / loot / skills / music /
          economy / projectiles / sky / tactics / tasks / dialogues / templates /
          materials(surfaces,groups,wb) / environment(raid_env.tres)
audio/    music / sfx / sfx/enemy
sprites/  enemies / items(generated) / npcs / ui / weapons
textures/ 世界贴图 + fx（弹孔/血迹）
ui/       game_theme.tres
tools/    武器贴图对齐 / SpriteFrames 打包 / 主题生成 / 弹孔压测 / mapgen 白模生成器
tests/    外部测试依赖说明
```

测试副本在仓库外：`...\default-workspace\_testbed`，测试脚本在 `_tools/`。

> 旧 FuncGodot/TrenchBroom 管线已完全移除；当前地图是 Godot 场景/CSG/模型。

---

## 4. 架构

### 4.1 持久数据

`Profile`（`user://profile_<slot>.json`，`VERSION = 6`）：

```text
stash / backpack
equipped_weapons[4] / equipment
skills / body_modifications / blacked_parts
known_recipes / workbench_tier
station_tools{workbench[],medical[]}     ← 工具架 v2
workbench_tools / medical_tool           ← 旧字段，仅迁移兼容
npc_affinity / dialogue_flags / unlocked_maps / currency
death_drop_mode / difficulty / stats / quick_items[10]
active_tasks / completed_tasks / task_progress
```

`CampaignState`（`user://campaign_<slot>.json`，TurnService 持有）：

```text
turn
areas（map_id → 补给/警戒/成长参数）
player_effects（回合 buff/debuff）
insurance_claims（待回保）
log
```

两者分开存：死亡只回滚 `Profile`，世界推进不回滚。

### 4.2 Raid 事务

```text
出击：Policy（保险）→ Profile 快照 → 场景
局内：只改运行时组件
撤离：sync_from_world → 津贴/好感 → TurnService.advance → 保存
阵亡：回滚 Profile → 死亡掉落/理赔 → TurnService.advance → 保存
超时/放弃：回滚 Profile → 装备保留 → TurnService.advance → 保存
```

### 4.3 物品模型

```text
ItemStack = item + count + weapon_state + durability + contents
WeaponState = magazine_ammo / loaded_ammo_id / current_durability /
              reload_stage / installed_attachments / hotkey / custom_name
```

`ItemData` 是共享 Resource；`ItemStack` 才随存档实例化。

### 4.4 事件/界面

- `EventBus`：命中、击杀、噪声、技能经验、战斗状态、`item_used` 等。
- `UiState`：Raid 内界面栈，统一 Tab/Esc/F1、暂停、鼠标模式。
- 基地面板：`BaseTurnPanel`（等待/报告/保险）、`MedicalTerminalPanel`、`WorkstationPanel`、`CharacterPanel`、`MerchantPanel`。

---

## 5. 系统速查

> 只给一句话定位；字段、公式、坑一律看对应参考文档，本文不维护第二份字段表。

| 系统 | 一句话 | 文档 |
|---|---|---|
| 输入 / UI | WASD 移动、左右键开火/瞄准、R 换弹、B 射击模式、X 弹种、E 互动、Tab 背包、F1 调试、1~0 武器/快捷物品、Esc 关界面 | [物品与界面](docs/开发参考/物品与界面.md)、[设置与存档](docs/开发参考/设置与存档.md) |
| 武器 / 弹药 / 配件 | 伤害在弹药；4 槽；1000 制耐久；普通/两段式/逐发换弹；配件按 `slot_id + tags` 匹配、可转接 | [武器系统](docs/开发参考/武器系统.md) |
| 投掷物 | 67 式破片 / 高爆 / EMP；数字键拿起、左键投掷 | [投掷物与爆炸物](docs/开发参考/投掷物与爆炸物.md) |
| 生命 / 黑肢 / 改造 | 7 部位、头胸归零死亡；黑肢惩罚统一 `get_limb_penalties()`；改造是物品，基地医疗终端安装 | [生命与改造](docs/开发参考/生命与改造.md) |
| 敌人 / AI | 人形/四足/无人机/炮塔；状态机 + 战术组件 + AI 导演；命中盒独立 | [敌人与AI](docs/开发参考/敌人与AI.md) |
| 制造 / 经济 / NPC | 工具架 v2（同品质取最高不叠加）；材料组替代、多配方变体；撤离津贴 + 商人好感 | [制造与经济](docs/开发参考/制造与经济.md) |
| 任务 / 对话 | `.tres` 数据驱动、事件推进；基地顶栏与 Tab 打开同一个面板 | [任务与商人对话](docs/开发参考/任务与商人对话.md) |
| 回合 / 区域 / 保险 | 每次出击 +1 回合；补给/警戒影响敌人数量与物资；保费 12%、3 回合 100% 回仓 | [回合制时间与区域状态](docs/开发参考/回合制时间与区域状态.md) |
| 世界 / 地图 | 地图 = 场景 + `MapData`；白模走 `tools/mapgen/`；门/门禁、物资池见文档 | [世界与地图](docs/开发参考/世界与地图.md) |
| 音乐 / 天空 / 存档 | 3 栏位；Profile 与 CampaignState 分开存 | [设置与存档](docs/开发参考/设置与存档.md)、[太空天空盒](docs/开发参考/太空天空盒.md) |
| 规划 / 待拍板 | 三条深化线的已定规则与未做项；需要拍板的清单 | [深化规划](docs/开发参考/深化规划.md)、[下一步决定](docs/下一步决定.md) |

---

## 6. 核心数据类

数据类全在 `scripts/data/`，字段以代码 `@export` 与对应参考文档为准：

- **物品链**：`ItemData`（`item_type` 0–9）→ `WeaponData` / `GearData` / `AmmoData` / `AttachmentData` / `ConsumableData` / `ToolData` / `ThrowableData` / `BodyModifierData`。
- **配方**：`CraftRecipeData` / `CraftIngredientData` / `MaterialGroupData`。
- **实例**：`ItemStack`（item + count + `weapon_state` + durability + contents）、`WeaponState`。
- **世界与敌人**：`EnemyData` / `MapData` / `LootPoolData` / `LootTableData` / `EnemyTacticsData`。
- **存档**：`Profile`（见 4.1）、`CampaignState`、`DifficultySettings`。
- **任务/对话**：`TaskData` / `TaskObjectiveData` / `TaskRewardData`；`DialogueData` / `DialogueNodeData` / `DialogueChoiceData`。

---

## 7. 内容扩展工作流

加内容只写 `.tres`，不改注册代码：`ContentRegistry` 递归扫描 `data/` 固定目录（物品/武器/配件/改造共用 `ITEM_DIRS`），任务/对话/材料组各有独立 Service 扫描。

**放哪个目录、必填哪些字段、怎么验证**统一见 [操作指南](docs/操作指南.md)；注册与命名空间见 [ContentRegistry 与命名空间](docs/ContentRegistry%20与命名空间.md)。

---
## 8. 测试与验收

### 8.1 规模

**58 套件 / 1324 项**。核心套件：

| 类别 | 套件 |
|---|---|
| 集成/回归 | `test_runner`（83）、`feel_runner`、`ui_runner`、`recovery_runner` |
| 武器/换弹 | `weapon_ammo`、`reload`、`reload_bar`、`per_round`、`shotgun`、`pistol_box`、`melee`、`fire_mode`、`spread`、`weapon_info`、`weapon_naming` |
| 物品/UI | `item`、`tag`、`category`、`drag`、`inventory_ui`、`hud_display`、`mod_drag`、`equipment_layers` |
| 生命/医疗 | `health_equipment`、`black_limb`、`medical_terminal`、`character`、`armor_auto`、`damage_durability` |
| 敌人 | `enemy`、`enemy_body_plan`、`enemy_tactics`、`enemy_director`、`enemy_hitbox` |
| 制造/经济 | `crafting_workbench`、`crafting_skill`、`npc`、`loot_world` |
| 回合/保险 | `turn`（35）、`turn_death`（9） |
| 对话 | `dialogue`（23） |
| 任务 | `task`（22） |
| 其他 | `music`、`stamina`、`ads`、`keybind`、`crouch_debug`、`interaction`、`access_gate`（24）、`perf`、`impact_sound`、`debug_items` |

### 8.2 命令

```powershell
# 全量（headless，测试副本在仓库外）
cd C:\Users\Pagliacci\Documents\deepseek-harness\default-workspace
.\_tools\run_all_suites.ps1
.\_tools\run_all_suites.ps1 -Only turn

# UI 快照（窗口模式）
.\_tools\run_ui_snapshots.ps1
.\_tools\run_ui_snapshots.ps1 -Update

# 地图白模：生成 + 验证（仓库区参数换 --spec/--out）
$godot = "F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path "D:\doomlike\Project Zero-G" --script res://tools/mapgen/build_map.gd
& $godot --headless --path "D:\doomlike\Project Zero-G" res://tools/mapgen/validate_life.tscn
& $godot --headless --path "D:\doomlike\Project Zero-G" res://tools/mapgen/validate_depot.tscn
```

日志在 `_tools\_suite_logs\`；UI 基线在 `%APPDATA%\Godot\app_userdata\doomlike_devtest\ui_snapshots\`。
测试只清 `doomlike_devtest`，不碰正式存档。

---

## 9. 关键坑 / 约定

1. **Autoload 顺序不能改**：GameState 依赖 SaveSystem/ContentRegistry；TurnService 依赖 GameState。
2. **碰撞层是位值**：player=1、enemy=2、world=4、projectile=8、interactable=16。
3. **尸体**：死亡后 Layer 改 16、Mask=4，加入 `lootable`。
4. **武器槽 4 个**（0/1 长枪、2 手枪、3 近战）。
5. **CharacterPanel 的“改造”是身体变异/器官，不是武器配件**。
6. **身体改造本体是 ItemData**；安装消耗本体+材料，卸下退回仓库；医疗等级来自 `medical` 技能。
7. **配件没有 frames/texture 不显示**，不要做占位图。
8. **身体装备 `covered_slots` 只对 `gear_slot == "armor"` 生效**。
9. **SpriteFrames 动画名统一**：`idle/fire/reload/reload_empty/reload_tactical/reload_stage_1/reload_stage_2`。
10. **WAV 循环**用真实时长，不用压缩后的 `data.size()`。
11. **导出用 `all_resources`**，注意动态资源 `.remap`。
12. **Raid 结算后** UiState 不再响应 Tab/Esc/F1。
13. **黑肢惩罚统一读 `HealthComponent.get_limb_penalties()`**。
14. **main 全物品靠 `GroundLoot.spawn_all_items`**，新增物品自动出现。
15. **配件 `requires_workbench=true`** 只能基地工作台装卸。
16. **器官 `requires_medical_terminal=true`** 只能基地医疗终端安装。
17. **工作台/医疗终端需要工具**；工具安装后不消耗。
18. **基地顶栏用“设施”菜单**，不要继续塞独立按钮，避免溢出。
19. **改名只写 `WeaponState.custom_name`**，统一用 `ItemStack.get_display_name()`。
20. **连发改件用 `fire_mode_override`**，不要改 `WeaponData.auto_fire`。
21. **护甲耐久在 `ItemStack.durability`**；有效护甲按 current/max 缩放。
22. **敌人战术用 `EnemyTacticsComponent`**，状态机只读移动目标。
23. **掩体优先 `enemy_cover` 组 Marker3D**，程序射线兜底。
24. **AI 导演只补人/控节奏**，不直接控制单个敌人。
25. **新存档字段**同时改 `Profile/SaveSystem/GameState._deep_copy`；战役字段改 `CampaignState/SaveSystem/TurnService`。
26. **新内容类型**同时改 `ContentRegistry` 的三张表、scan、register match。
27. **生产前冷导入 + 导出启动**，不要只跑编辑器。
28. **改 `UiSkin.build_theme()` 后重新生成 `ui/game_theme.tres`**（`tools/make_ui_theme.gd`）。
29. **光照是共享资源**：环境改 `tools/make_raid_env.gd` 后重生成 `data/environment/raid_env.tres`（不用重生成地图）；灯具亮度/衰减在 `build_map.gd` 的 `_build_lights()`，改完必须重跑生成器。不要只改单张地图的 WorldEnvironment。
30. **不要用 PowerShell 5.1 `Set-Content -Encoding utf8` 改 `project.godot`**：会写 BOM；用 `[System.IO.File]::WriteAllText(path, text, UTF8Encoding($false))`。
31. **死亡掉落是难度选项**：新手可选装备保留/不掉落；ALL 下阵亡会掉武器/穿戴物/背包内容，保险 100% 必回但只保武器/穿戴物（含背包内）。

---

## 10. 下一步

路线与优先级只维护在 [未来规划](docs/未来规划.md)；需要拍板的事项只在 [下一步决定](docs/下一步决定.md)。本文不重复列表。

当前最靠前的三件事：

1. **关卡内容**：把已实现的 `AccessGate` 接到 D 区 / 保税笼 / 医疗区钥匙房（需定解锁条件），再排医疗区。
2. **精英/BOSS 原型**：按 [未来规划 §8 技术选型](docs/未来规划.md) 用 Beehave 做一个仓库区精英，不动现有状态机。
3. **技术债**：拆 `base_screen.gd` / `inventory_panel.gd` / 缓存 `_limb_penalties()`，见未来规划 §6。

### 暂不做

- 大规模 3D 化/换引擎。
- 完整器官义体树（先跑通现有安装/卸下/存档/效果）。
- 为配件组合烘焙整套枪图（分层够用）。

---

## 11. 文档索引

| 主题 | 文档 |
|---|---|
| 操作/加内容/调试 | [docs/操作指南.md](docs/操作指南.md) |
| 武器/弹药/配件/换弹/近战/弹孔 | [docs/开发参考/武器系统.md](docs/开发参考/武器系统.md) |
| 物品/UI/HUD/快捷栏/容器 | [docs/开发参考/物品与界面.md](docs/开发参考/物品与界面.md) |
| 投掷物/爆炸/手持 | [docs/开发参考/投掷物与爆炸物.md](docs/开发参考/投掷物与爆炸物.md) |
| 生命/黑肢/改造/难度 | [docs/开发参考/生命与改造.md](docs/开发参考/生命与改造.md) |
| 敌人/AI/战术/掉落 | [docs/开发参考/敌人与AI.md](docs/开发参考/敌人与AI.md) |
| 制造/经济/NPC | [docs/开发参考/制造与经济.md](docs/开发参考/制造与经济.md) |
| 任务/对话/好感 | [docs/开发参考/任务与商人对话.md](docs/开发参考/任务与商人对话.md) |
| 工具/技能/材料深化 | [docs/开发参考/深化规划.md](docs/开发参考/深化规划.md) |
| 回合/区域/保险 | [docs/开发参考/回合制时间与区域状态.md](docs/开发参考/回合制时间与区域状态.md) |
| 设置/按键/存档/体力/音乐 | [docs/开发参考/设置与存档.md](docs/开发参考/设置与存档.md) |
| 世界/地图/物资/导出 | [docs/开发参考/世界与地图.md](docs/开发参考/世界与地图.md)、[docs/设计图/生活区设计.md](docs/设计图/生活区设计.md)、[docs/设计图/仓库区设计.md](docs/设计图/仓库区设计.md) |
| 内容注册/命名空间 | [docs/ContentRegistry 与命名空间.md](<docs/ContentRegistry 与命名空间.md>) |
| 天空盒 | [docs/开发参考/太空天空盒.md](docs/开发参考/太空天空盒.md) |
| 路线/待拍板 | [docs/未来规划.md](docs/未来规划.md)、[docs/下一步决定.md](docs/下一步决定.md) |
| 回合设计讨论 | [docs/设计讨论-回合制时间.md](docs/设计讨论-回合制时间.md) |
| 素材与授权 | [docs/素材与授权.md](docs/素材与授权.md) |

---

文档版本：v2.25
最后更新：2026-11-28，文档整合（合并规划/授权/操作指南，主文档改为索引式；新增 `AccessGate`）。