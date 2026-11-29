# 敌人与 AI

合并自 `敌人AI战术.md`、`AI导演与战术测试场.md`、`敌人命中盒.md`、`非人形与非生物敌人.md`、`敌人掉落与调整.md`。字段名、接口名、测试名以代码为准。

## 1. EnemyData 字段

```gdscript
id, display_name
body_plan: int          # 0 人形 / 1 四足 / 2 无人机 / 3 炮塔
is_biological: bool
max_health, move_speed, tint_color
hover_height, body_radius, body_height, body_offset_y
behavior: int           # 0 近战 / 1 远程
primary_weapon, sidearm, equipment_layout
armor_item, helmet_item, hands_item, legs_item, rig_item
armor, damage_profile, damage_vs_mechanical
sprite, sprite_height, sprite_modulate, hide_mesh
squad_id: String, tactics: EnemyTacticsData
carried_items, ammo_drop_count, loot_table, equipment_drop_chance
```

`ammo_drop_id` 已弃用：子弹口径由 `primary_weapon`（无则 `sidearm`）的 `caliber` 自动决定。

## 2. 四种体型

| BodyPlan | 值 | 命中盒 | 生命分配 | 移动 |
|---|---:|---|---|---|
| `HUMANOID` | 0 | 7 部位 | 头 20% / 胸 35% / 腹 15% / 四肢各 7.5% | NavMesh 地面 |
| `QUADRUPED` | 1 | 头 / 胸 / 腹 | 头 20% / 胸 80% | NavMesh 地面 |
| `DRONE` | 2 | 头 / 胸 | 头 15% / 胸 85% | 直线悬浮，无重力 |
| `TURRET` | 3 | 头 / 胸 | 头 10% / 胸 90% | 固定，可转向 |

头或胸归零即死；非人形的“头”是弱点/传感器。未使用的命中盒会隐藏并关闭碰撞层。非人形默认不显示人形立绘，用带 `tint_color` 的占位网格（胶囊/圆柱）；设了 `sprite` 则优先显示立绘。

## 3. 部位命中盒

```text
Enemy (CharacterBody3D, collision_layer = 0)
  ├── CollisionShape3D   # 只做移动/世界碰撞，不挡子弹
  └── Hitboxes (Node3D)  # 各自 StaticBody3D, layer 2
      Head / Thorax / Stomach / LeftArm / RightArm / LeftLeg / RightLeg
      body_part = "head" / "thorax" / "stomach" / "left_arm" …
```

```gdscript
EnemyHitbox.take_damage() → _enemy.take_damage_part(amount, body_part, hit_position, hit_direction)
Enemy.take_damage_part()  → _health_component.take_damage(amount, hit_position, hit_direction, part_id)
```

`HealthComponent.take_damage()` 的 `part_id` 可选：有则精确部位，无则按命中高度推断，旧 `take_damage(amount)` 不受影响，敌人与玩家共用多部位生命。

死亡：`Enemy._stop_and_drop_corpse()` 打开主胶囊 Interactable 层供搜刮，所有 `EnemyHitbox.collision_layer = 0`，尸体不再被子弹命中。活着时命中盒参与交互射线，但 `get_interact_label()` 返回空，不显示搜刮。

## 4. 小队战术

同一 `squad_id`、在 `squad_radius` 内的敌人组队，按实例 id 排序分配角色：

| 角色 | 行为 |
|---|---|
| `point` | 正面追击 / 保持距离 |
| `flank` | 计算玩家侧翼点并移动 |
| `support` | 向玩家方向做射线找遮挡，站掩体 |

`EnemyTacticsData`：`enabled`、`squad_radius`、`update_interval`、`cover_search_radius`、`cover_candidates`、`flank_distance`、`prefer_cover_roles`。

```gdscript
EnemyTacticsComponent: get_move_target(default_target) / get_role_name()
                       has_cover() / get_cover_position()
Enemy: move_towards_player()          # 使用战术目标
       get_tactical_move_target(...)  # 远程攻击状态使用
```

远程攻击状态有侧翼/掩体目标时移过去，同时继续面向玩家射击；无战术目标时退回原“理想距离/后退”逻辑。不改 `EnemyStateMachine` 核心，状态机仍负责 idle/patrol/chase/search/attack，组件只提供移动目标；没有 `tactics` 的敌人行为完全不变。

扩展新角色：扩展 `Role` 与 `get_move_target` → `EnemyTacticsData` 加参数 → 状态机或导演读取组件，不必改移动/开火核心。

## 5. AI 导演、掩体与测试场

`EnemyDirector`（独立 Node，挂 `main.tscn`）：`min_alive = 2`、`max_alive = 6`、`wave_size = 2`、`reinforcement_interval = 12`。

- 统计存活敌人，低于 `min_alive` 且冷却结束就从 `enemy_spawn` 点补人，不超过 `max_alive`
- 阵容来自 `MapData.enemy_roster_ids` / `enemy_scene`，不直接控制单个敌人
- 信号：`wave_spawned(count)`、`pressure_changed(alive, maximum)`
- 后续波次、压力曲线、Boss、事件都只扩展这个 Node

掩体标记：地图作者摆 `enemy_cover` 组 `Marker3D`。组件优先找 `cover_search_radius` 内、玩家到该点有遮挡的标记，无标记才用射线在玩家周围采样；`point/flank/support` 仍由 `squad_id` 分配。

测试场：`scenes/main.tscn` 的 `Map/TacticalArena`，4 组 `StaticBody3D` 掩体各带一个 `enemy_cover` 标记（x≈34~40），保留 9 个 `enemy_spawn`、灰盒池里的 `ranged_scav_rifle_tactical`、main 全物品展示。

## 6. 掉落来源

| 来源 | 字段 | 规则 |
|---|---|---|
| 携带物 | `carried_items` | 必掉，固定物品/数量 |
| 子弹 | `ammo_drop_count` | 必掉，口径跟随武器 |
| 随机战利品 | `loot_table` | 按权重抽 0~N 次 |
| 装备栏 | `primary_weapon` / `armor_item` / `helmet_item` / `hands_item` / `legs_item` / `rig_item` | 武器必掉；其余按 `equipment_drop_chance` 概率保留 |

当前数值：近战拾荒者无武器、掉 0 发、掉率 0.35；黄壳手枪手 9×19mm 掉 8 发；黄壳枪手 7.62×39mm 掉 12 发；装备掉率默认 0.35。

战利品表（`min_rolls = 0`、`max_rolls = 1`）：

| 表 | 内容（相对权重） |
|---|---|
| `loot_scav_common` | 医疗包 1.0、头盔 0.15、弹挂 0.1 |
| `loot_scav_pistol` | 医疗包 0.8、头盔 0.15、弹挂 0.1 |
| `loot_scav_rifle` | 医疗包 0.8、护甲 0.15、头盔 0.1 |

权重是相对值：0.8+0.15+0.1=1.05，医疗包约 76%。

## 7. 调参速查

- 子弹：`ammo_drop_count`（0=不掉，20=每次 20 发，口径仍自动匹配）
- 抽取次数：`min_rolls` / `max_rolls`（`0~1` 可能不掉，`1~1` 必掉 1 件，`1~2` 最多 2 件）
- 单件掉率：`entries` 的 `weight` / `min_count` / `max_count`；想必定掉就移到 `guaranteed`
- 护甲/头盔/弹挂：`equipment_drop_chance`（1.0 全掉，0.0 只掉武器；武器始终掉）
- 完全固定：用 `carried_items`，不吃权重
- 常用：只减子弹 8→5 / 12→8；减药品装备改 `0~1` 或降权重；减护甲 0.35→0.2
- 掉落表共享，改 `loot_scav_rifle` 影响所有引用者；不要把子弹写进 `loot_table`，统一用 `ammo_drop_count`
- 改完 `.tres` 需重启或等 Godot 重新导入；掉落是运行时随机，测试多杀几次看均值

## 8. 非生物（机械体）

`is_biological = false` 时 `HealthComponent` 所有部位类型设为 `mechanical`：

- **免疫**流血、中毒、燃烧（`DamageController.BIOLOGICAL_EFFECTS` 含 burn），**受到** EMP 影响（`MECHANICAL_EFFECTS`）
- 伤害仍吃 `damage_profile.mechanical` 与 `damage_vs_mechanical` 倍率
- 掉落照常配 `loot_table` / `carried_items` / 武器装备；不需要贴图，用占位网格 + `tint_color`

示例：`quadruped_scav` 四足拾荒兽（生物、近战、HP 70、速度 3.2、胸部为主体）、`drone_scav` 侦察无人机（机械、远程、HP 45、速度 4.0、悬浮 2 米、手枪）、`turret_scav` 自动炮塔（机械、远程、HP 90、速度 0、固定、360° 视野、步枪）。对应 `data/enemies/*.tres`，已加入 `data/maps/graybox.tres` 的 `enemy_roster_ids` 与 `RaidSession.DEFAULT_ROSTER`。

## 8.1 受击血雾与惨叫

![受击血雾](../设计图/blood_hit_preview.png)


只有 `is_biological = true` 的敌人会触发；机械体（无人机/炮塔）不掉血雾、不惨叫。

**EnemyData 字段**（`scripts/data/enemy_data.gd`，每个敌人在自己的 `.tres` 里配）：

| 字段 | 默认 | 说明 |
|---|---:|---|
| `blood_amount` | 16 | 每次命中的血粒子基准数量；0 = 不出血 |
| `blood_color` | 暗红 | 血雾颜色；感染体用偏绿，四足兽用偏褐 |
| `scream_streams` | 空 | 惨叫变体数组，建议 2~3 个；空 = 不惨叫 |
| `scream_pitch_min/max` | 0.92/1.12 | 每次惨叫随机音高范围，避免机械重复 |
| `scream_volume_db` | -2 | 基础音量；每次再随机 ±1.5 dB |
| `scream_cooldown` | 0.45 | 同一敌人的惨叫间隔，防止霰弹/连射叠成一团 |
| `scream_max_distance` | 30 | 3D 音源最远距离 |

**当前配置**：

| 敌人 | 血量 | 惨叫音高 | 备注 |
|---|---:|---|---|
| `melee_scav` / `ranged_scav_*` | 14~18 | 0.95~1.12 | 女性声线（Hurt01~03） |
| `zombie_scav` | 24 | 0.78~0.92 | 女性声线降调，偏感染体 |
| `quadruped_scav` | 30 | 0.55~0.72 | 女性声线大幅降调，听感偏兽 |
| `drone_scav` / `turret_scav` | — | — | 机械体，不出血/不惨叫 |

实现位置：`Enemy._apply_damage()` → `_spawn_blood()` / `_play_hit_scream()`。命中时：

- **空中血滴**：`scenes/effects/blood_spray.tscn`，数量约 `blood_amount × 2.8`，贴图血滴 + 随机旋转/缩放/速度，朝攻击来源喷。
- **地面/墙面血斑**：`scenes/effects/blood_decal.tscn`，A 的 1024 血斑贴图按表面法线贴附；周围再生成一圈 C 风格小血点，模拟粘附。血斑保留 22 秒，最后 4 秒淡出；最多同时 36 组。
- 爆头血量 ×1.6、四肢 ×0.7；喷溅方向朝攻击来源（入口喷血），并带随机上抛。
- 霰弹多颗弹丸命中时共享 `scream_cooldown`，通常只出一声；血雾/血斑各自有数量上限，避免刷爆。
- 贴图/血点来源与 MIT 许可见 [素材与授权](../素材与授权.md)。

惨叫变体随机选一个，并避免连续两次同一个；`pitch_scale` 每次随机，同一敌人连续挨打也不会完全重复。霰弹多颗弹丸命中时共享 `scream_cooldown`，通常只出一声。
## 9. 新增敌人

1. 复制 `data/enemies/drone_scav.tres` 改 `id`、`body_plan`、`is_biological`、`max_health`、`move_speed`；远程必须有 `primary_weapon` 与 `equipment_layout`。`ContentRegistry` 自动扫描 `data/enemies/`，无需注册表代码
Mod 敌人：复制 `data/enemies/*.tres` 改 `id` / `tint_color` / `sprite_modulate` 等，地图 `enemy_roster_ids` 用完整 id（`包id:敌id`）；详细格式见项目外 `Mod 操作手册.md`。

2. 在 `MapData.tres` 的 `enemy_roster_ids` 加 id（`core:` 前缀可选），`enemy_count_range` 控数量；刷怪点仍是 `enemy_spawn` 组的 `Marker3D`，`RaidSession` 随机挑点挑阵容
3. F6 直跑地图没有 `MapData`，走 `RaidSession.DEFAULT_ROSTER`，把 id 加进该数组即可刷出
4. 换贴图：设 `sprite` / `sprite_height` / `sprite_modulate` / `hide_mesh`，设了就隐藏占位网格
5. 更精确命中盒：在 `Enemy._configure_hitboxes()` 加 `BodyPlan` 分支

限制：四足/炮塔碰撞体与命中盒是预设近似，非模型骨骼；无人机直线悬浮不绕墙，复杂室内需避障；炮塔不巡逻不换位；无专属死亡动画/尸体模型，仍走“旋转尸体 + 掉落”；机械体尚无断电/过热/过载机制。

## 10. 图鉴

`scenes/main.tscn` 的 `EnemyShowcase`（约 `(-30,0,10)`，脚本 `scripts/ui/enemy_showcase.gd`）遍历 `ContentRegistry.all_enemies()` 生成展示台，标签显示名字/体型/生物或机械/HP；展示体 `process_mode = DISABLED`、移出 `enemy` 组、命中盒与本体碰撞关闭，不追玩家、不开枪、不干扰 `EnemyDirector` 与战术系统。布局参数 `columns = 7`、`spacing = Vector2(2.9, 3.8)`。新增 `.tres` 后重进 main 自动多一个展示位。

## 11. 测试

- `EnemyTacticsRunner`（4 项）：战术数据、Tactics 组件、3 人小队 point/flank/support、flank 目标
- `EnemyDirectorRunner`（7 项）：main 挂载导演、min/max 存活配置、测试场掩护点、保留刷怪点、战术敌人已注册、清场后无敌人、导演补人
- `EnemyHitboxRunner`（8 项）：7 个部位盒、主胶囊不挡子弹、盒在 Enemy 层、头部命中扣头部血、头部伤害不误伤胸部、腹部命中扣腹部血、可被击杀、死亡后命中盒关闭
- `EnemyBodyPlanRunner`（16 项）：注册三例、四足/无人机/炮塔体型、四足只保留头胸腹且 80% 生命在胸部、无人机无重力全身机械免疫流血中 EMP、炮塔不水平移动、核心部位归零即死
- `tools/test_blood_scream.tscn`：生物命中生成血雾、惨叫播放且音高/变体变化、机械体不触发（手动验证）

```powershell
& "C:\...\_tools\run_all_suites.ps1" -Only enemy_body_plan
```

## 12. 相关文件

- `scripts/data/enemy_data.gd` / `scripts/data/enemy_tactics_data.gd`
- `scripts/entities/enemy.gd` / `enemy_hitbox.gd` / `enemy_tactics_component.gd` / `health_component.gd`
- `scripts/entities/enemy_states/enemy_ranged_attack_state.gd`、`scripts/raid/enemy_director.gd`、`scripts/ui/enemy_showcase.gd`
- `scenes/entities/enemy.tscn` / `scenes/main.tscn`
- `data/tactics/scav_squad.tres`、`data/enemies/ranged_scav_rifle_tactical.tres`、`data/maps/graybox.tres`
