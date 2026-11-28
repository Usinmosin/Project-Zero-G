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

**58 套件 / 1314 项，全部通过**。运行方式与套件列表见第 8 节。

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
| 存档 | ✅ | 3 栏位，Profile + CampaignState 分开保存，自动 `.bak` |
| 测试 | ✅ | 58 套件 / 1314 项 |

---

## 3. 目录

```text
scenes/   main.tscn / base.tscn / entities / loot / maps / ui / world / effects / items
scripts/  base / data / entities / effects / map / raid / services / ui / world
data/     items(ammo,tools,throwables) / weapons / attachments / body_modifications /
          equipment / enemies / maps / npcs / loot / skills / music /
          economy / projectiles / sky / tactics / tasks / dialogues / templates /
          materials(surfaces,groups,wb)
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

### 5.1 输入 / UI

| 输入 | 行为 |
|---|---|
| WASD / Space / Shift / C | 移动 / 跳 / 跑 / 蹲 |
| 鼠标左/右 | 开火 / 瞄准 |
| R | 换弹 |
| B | 射击模式（支持的枪） |
| X | 切换弹种 |
| E | 互动/搜刮 |
| Tab | 背包 |
| F1 | 调试面板 |
| 1~0 | 武器或快捷物品 |
| Esc | 关最上层界面/暂停 |

### 5.2 武器 / 弹药 / 配件

- `WeaponData`：`weapon_class / fire_rate / max_ammo / reload_time / spread_angle / max_durability / mod_slots / tags / aim_fov / 近战参数 / 音效/动画`。
- 第一人称贴图位置：`screen_offset / screen_scale / sprite_offset` 用 `tools/weapon_aligner.tscn` 可视化调，导入新图先跑 `--audit` 体检（见《操作指南/武器贴图对齐》）。
- `WeaponState` 随武器保存弹匣、弹种、耐久、配件、热键、自定义名。
- 弹种：`AmmoData` 决定伤害、弹丸数、对生物/机械/护甲系数、状态效果；X 只列已拥有弹种。
- 配件：`AttachmentData` 用 `slot_id/tags/granted_tags` 匹配；转接口允许嵌套；`AttachmentService` 缓存有效属性。
- 换弹：普通、两段式、逐发；切枪会保留/取消阶段；无动画时贴图移出屏幕。
- 耐久：1000 制，`WeaponState.current_durability`；低于阈值散布变差。
- 近战：`WeaponClass.MELEE`，扇形判定；三棱军刺 `melee_sanleng`。

### 5.3 生命 / 黑肢 / 改造

- `HealthComponent`：7 部位（头/胸/腹/左右手/左右腿），头/胸归零死亡，其他黑肢。
- 黑肢惩罚统一 `get_limb_penalties()`：移动/跳跃/散布/换弹/后坐。
- 护甲按部位覆盖；`ItemStack.durability` 存耐久。
- `BodyModifierData` 是物品，安装到 `Profile.body_modifications`；效果由 `HealthComponent` 应用。
- 术后虚弱：安装后 1 回合 `post_op_weakness`（最大生命/体力/散布/换弹），可在基地等待恢复；`TurnService.EFFECT_DEFS` 可扩展。
- 手术包：`ConsumableData.restore_blacked_parts`，修复一个黑肢；头/胸不可手术。

### 5.4 敌人 / AI

- `EnemyData`：`body_plan`（人形/四足/无人机/炮塔）、生物/机械、感知/攻击/巡逻、装备、掉落、立绘。
- `EnemyStateMachine`：idle/patrol/chase/search/attack；战术组件只提供移动目标。
- 战术：`EnemyTacticsComponent` 分配 point/flank/support；掩体 Marker3D 组 `enemy_cover`。
- `EnemyDirector` 控制补人/节奏，不直接操作单个敌人。
- 掉落：武器必掉；护甲/头盔/弹挂按 `equipment_drop_chance`；额外 `loot_table`。

### 5.5 物资 / 地图

- 地面刷新：`LootSpawnPoint` + `LootPoolData`；容器：`LootContainer` + E 搜索。
- `LootPoolData`：基础表、贵重表、贵重率、数量倍率、最大堆数、空箱率；实例可覆盖。
- 回合补给会乘到数量/贵重率（`TurnService.get_loot_modifiers`）。
- `MapData`：id/display_name/scene/min_level/enemy_count_range/roster/时限/撤离停留；地图是 Godot 场景/CSG/模型，生活区与仓库区用 `tools/mapgen/` 白模生成器。
- 门与门禁：普通门 `scenes/world/door.tscn`（E 开关）；条件门禁 `scenes/world/access_gate.tscn`（`required_item_id` / `consume_key` / `min_total_level` / `required_flag`，解锁只在本次战局有效），白模 spec 里 opening 写 `kind: "gate"` 即生成。
- 当前地图：`map_life_1`（生活区·栖木环，新手）、`map_depot_1`（仓库区·锚点坞，中等）、`map_z_1`（武装区占位）、`map_graybox`（灰盒测试）。

### 5.6 回合 / 区域 / 保险

- 1 次出击结束 = +1 回合；基地等待 1/3/5 回合；任何难度死亡都 +1。
- 区域：补给/警戒；等待时生活区警戒下降、医疗/武装上升；高警戒压补给。
- 敌人数量按警戒插值；物资按补给缩放。
- 死亡掉落：新档难度可选全部掉落 / 武器/穿戴物保留 / 不掉落；标准/困难默认 ALL，简单默认装备保留；超时/放弃保留装备；仓库安全。
- 保险：所有已装备/背包内武器与穿戴物都可投保；只收保费（12%，最低 ¥10，按耐久），无件数上限，死亡后 3 回合（高警戒 +1）**100% 必回仓库**；不自动装备。
- 详细规则见 `docs/开发参考/回合制时间与区域状态.md`。

### 5.7 制造 / 经济 / NPC

- 工作台 + 工具架 v2（`StationToolRack`：不限格、按 `station_tags` 过滤、同品质取最高不叠加）+ 医疗终端工具架；配方 `CraftRecipeData` 支持技能、材料、工作台等级、工具品质、成功率、时间、批量、拆解。
- 制造/拆解即时完成；材料替代走 `MaterialGroupData`（`CraftIngredientData.material_group`），同一物品可用 `ItemData.craft_recipes` 配多个配方变体。
- 资金：`Profile.currency`；撤离津贴 = 保底 + 带出估值比例；商人物品/收购/好感度。
- 医疗终端：安装/卸下身体改造，需要医疗工具/等级/材料；失败率由 `install_risk` × 难度。
- 商人对话：`data/dialogues/<npc_id>.tres` + `DialogueService`；选项支持好感门槛、一次性旗标、给物品/解锁/资金等 effects，见 `docs/开发参考/商人对话.md`。
- 任务：`data/tasks/*.tres` + `TaskService`；击杀/撤离/对话/购买事件推进，基地顶栏和 Tab 顶部「任务」打开同一个 `TaskPanel`，见 `docs/开发参考/任务系统.md`。

### 5.8 音乐 / 天空盒 / 存档

- `MusicManager`：菜单/基地/关卡/战斗音乐，交叉淡化；WAV/OGG/MP3 循环。
- 天空盒：`data/sky/space_sky.tres` 全地图共用；程序化星云/星点 + NASA 哈勃火星圆盘贴图。
- 存档：3 栏位；`SaveSystem` 存 Profile + CampaignState；测试副本改 `doomlike_devtest`。

---

## 6. 核心数据类

| 类 | 关键字段 |
|---|---|
| `ItemData` | id, display_name, description, icon, volume, weight, max_stack, base_value, item_type(0–9), caliber, craft_recipe / craft_recipes, material_tags / material_form / material_tier |
| `CraftRecipeData` | required_skill_id/level, required_crafting_level, base_success_chance, success_chance_per_level, station_tier, required_qualities, ingredients, output_count, disassemble_yield, variant_name |
| `MaterialGroupData` | id, display_name, members（可替代材料） |
| `WeaponData` | weapon_class, fire_mode, fire_rate, max_ammo, reload_time, spread_angle, max_durability, mod_slots, tags, aim_fov, 音效/动画, 近战参数 |
| `WeaponState` | fire_mode, magazine_ammo, loaded_ammo_id, preferred_ammo_id, current_durability, reload_stage, installed_attachments, hotkey, custom_name |
| `ItemStack` | item, count, weapon_state, durability, contents |
| `GearData` | gear_slot, armor_value, max_durability, covered_slots, layer, encumbrance, storage_volume/weight/accepts, status_resistance |
| `AttachmentData` | slot_id, tags, granted_tags, adapter_slot_id, visuals, 属性修正, aim_fov_override, requires_workbench/skill/items |
| `BodyModifierData` | category, part_id, health_bonus, damage_multiplier, replace_limb, install_risk, post_op_effect_id/turns, required_skill/items |
| `AmmoData` | damage, pellets_per_shot, is_default, 对生物/机械/护甲系数, 状态效果, projectile_speed, gravity, whiz_sound |
| `ConsumableData` | heal_amount, use_time, restore_blacked_parts, cure_bleed/burn/poison/emp |
| `EnemyData` | body_plan, is_biological, max_health, behavior, 感知/攻击/巡逻, equipment, carried_items, loot_table, sprite |
| `MapData` | id, display_name, scene, min_level, enemy_count_range, enemy_roster_ids, raid_time_limit, extraction_hold_time |
| `LootPoolData` | loot_table, valuable_table, valuable_chance, count_multiplier, max_total_stacks, empty_chance |
| `Profile` | 见 4.1 |
| `CampaignState` | turn, areas, player_effects, insurance_claims, log |
| `DialogueData` / `DialogueNodeData` / `DialogueChoiceData` | npc_id/start_node；节点文本/next/choices；选项条件/好感/once/effects |

---

## 7. 内容扩展工作流

| 加什么 | 放哪里 | 关键点 |
|---|---|---|
| 物品 | `data/items/*.tres` | `ItemData`，id 唯一；堆叠/重量/价值 |
| 武器 | `data/weapons/*.tres` | `WeaponData`，弹道/音效/动画/后坐力 |
| 配件 | `data/attachments/*.tres` | `AttachmentData`，槽位/标签/转接口 |
| 弹药 | `data/items/ammo/*.tres` | `AmmoData`，生物/机械/护甲系数 |
| 身体改造 | `data/body_modifications/*.tres` | `BodyModifierData` + 医疗等级/材料 |
| 制造配方 | 物品 `.tres` 的 `craft_recipe` / `craft_recipes` | 技能/材料组/工作台/工具品质/成功率；多变体各出一张卡 |
| 材料组 | `data/materials/groups/*.tres` | `MaterialGroupData`，配方用 `material_group + group_count` |
| 投掷物 | `data/items/throwables/*.tres` | `ThrowableData`，`detonation_type` 决定破片/高爆/EMP |
| 装备 | `data/items/*.tres` | `GearData`，`gear_slot` 对应布局 |
| 敌人 | `data/enemies/*.tres` | `EnemyData` + 装备/掉落；可选 tactics |
| 战术/掩体 | `data/tactics/*.tres` / Marker3D | `enemy_cover` 组优先 |
| 掉落/物资池 | `data/loot/*.tres` / `pools/*.tres` | 表 + `LootPoolData` |
| 地图 | `data/maps/*.tres` + 场景 | `MapData` + 刷怪/撤离/导航；白模走 `tools/mapgen/` |
| 任务 | `data/tasks/*.tres` | `TaskData` + 目标/奖励；`TaskService` 扫描，不改注册代码 |
| 商人对话 | `data/dialogues/<npc_id>.tres` | `DialogueData` 树，好感门槛/一次性旗标/effects |
| BGM | `data/music/*.tres` | `MusicTrackData` |

新增内容不改注册代码；`ContentRegistry` 按目录扫描，物品/武器/配件/改造共用 `ITEM_DIRS`；任务/对话/材料组各有独立 Service 扫描。

---

## 8. 测试与验收

### 8.1 规模

**58 套件 / 1314 项**。核心套件：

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
29. **不要用 PowerShell 5.1 `Set-Content -Encoding utf8` 改 `project.godot`**：会写 BOM；用 `[System.IO.File]::WriteAllText(path, text, UTF8Encoding($false))`。
30. **死亡掉落是难度选项**：新手可选装备保留/不掉落；ALL 下阵亡会掉武器/穿戴物/背包内容，保险 100% 必回但只保武器/穿戴物（含背包内）。

---

## 10. 下一步

### 建议优先

1. **精英/BOSS 迁移**：设计讨论里的 `EliteData` 路线；当前未实现。
2. **回合系统深化**：事件卡、合约、动态商人、情报精度；先试玩当前等待/保险数值。
3. **敌人 AI**：压制、撤退、换弹掩护、掩体导航可达性。
4. **内容/地图**：生活区/仓库区已出白模；下一步做通用 `AccessGate`（D 区/保税笼/医疗钥匙房）、医疗区，再补正式美术。
5. **UI/UX/音频**：本地化、脚步/换弹/搜刮细分、AI 听觉联动。

### 暂不做

- 大规模 3D 化/换引擎。
- 完整器官义体树（先跑通现有安装/卸下/存档/效果）。
- 为配件组合烘焙整套枪图（分层够用）。

> 需要拍板的事项集中记录在 `docs/下一步决定.md`。

---

## 11. 文档索引

| 主题 | 文档 |
|---|---|
| 操作/调试/内容制作 | `docs/操作指南/调试与测试.md`、`docs/操作指南/内容制作速查.md` |
| 武器/配件/换弹/近战 | `docs/开发参考/武器系统.md` |
| 物品/UI/HUD/快捷栏 | `docs/开发参考/物品与界面.md` |
| 生命/黑肢/改造 | `docs/开发参考/生命与改造.md` |
| 敌人/AI/掉落 | `docs/开发参考/敌人与AI.md` |
| 制造/经济/NPC | `docs/开发参考/制造与经济.md` |
| 商人对话/好感度 | `docs/开发参考/商人对话.md` |
| 任务/进度/奖励 | `docs/开发参考/任务系统.md` |
| 世界/地图/物资/导出 | `docs/开发参考/世界与地图.md`；`docs/设计图/生活区设计.md`、`docs/设计图/仓库区设计.md` |
| 设置/按键/存档/体力/音乐 | `docs/开发参考/设置与存档.md` |
| 内容注册/命名空间 | `docs/ContentRegistry 与命名空间.md` |
| 回合/区域/保险 | `docs/开发参考/回合制时间与区域状态.md` |
| 天空盒 | `docs/开发参考/太空天空盒.md` |
| 未来规划/待决定 | `docs/未来规划.md`、`docs/下一步决定.md` |
| 素材授权 | `docs/素材来源与授权.md`、`docs/音效来源与许可.md` |

---

文档版本：v2.25
最后更新：2026-11-28，文档校对（与代码对齐：`Profile.VERSION = 6`、`station_tools`、`TurnService.AREA_PROFILES` 四图、`ItemType` 0–9、材料组替代）。
