# 设计方案：人体改造 · CDDA 式 CBM（研究稿）

> **2026-11-29 已拍板**：`1A` 基地充电、`2A+B` 保留失败率/术后虚弱并加麻醉剂消耗、`3A` `V` 列表 + 数字键（暂用，后期可能改）、`4` **不按身体部位占位**——所有 CBM 共用一个无限插槽，按 `max_install` 决定重复安装（储电类可无限，主动技能类只能 1 件）、`5A` 先做 P1。
>
> **P1 已落地**：
> - 数据：`BodyModifierData` 新增 `is_bionic / max_install / power_capacity_kj / passive_drain_w / spread_multiplier / recoil_multiplier / move_speed_multiplier / melee_damage_multiplier / active_* / install_anesthetic`。
> - `BionicService`：容量（基础 50 kJ + 储电 CBM）、安装上限、主动列表、充电费用。
> - 物品：`cbm_subdermal_plating`（减伤 8%）、`cbm_joint_servo`（移速 +8%）、`cbm_targeting`（散布 ×0.88、后坐 ×0.90、常开 5W）、`cbm_blood_filter`（流血/中毒抗性 50%）、`cbm_power_storage`（+100 kJ，可重复装）、`cbm_adrenaline`（主动：8 秒无限体力 + 近战 ×1.2，耗 20 kJ / 冷却 60 秒 / 术后虚弱 6 秒）、`anesthetic`（麻醉剂）。
> - 医疗终端：显示电力条与「充满（¥）」按钮；安装检查上限、消耗本体 + 麻醉剂 + 材料、失败率/术后虚弱；卸下退一个本体。
> - 局内：`PlayerBionics` 节点负责电力、被动系数（移速/散布/后坐/近战）、主动技能输入（`V` 激活第一个、`1~9` 按热键）、HUD 电力显示；玩家速度、体力（肾上腺素无限）、武器散布/后坐/近战都已接入。
> - 测试：`bionic_runner` 21 项；全量 61 套件 / 1454 项。
>
> **P1 未做**：指尖激光/隐身/冲击波/单分子刃/EMP（P2/P3）、旧 4 件改造迁移、夜视。
> 2026-11-29。现状只有 4 件「身体改造」物品（生命加成/受伤倍率/机械肢体），玩法薄；目标是把它们改成 CDDA 的 **CBM（Bionic Module，仿生模块）**：有安装位置、有电力、有被动/主动技能、有代价。

---

## 1. 现状与问题

| 项 | 现状 |
|---|---|
| 数据 | `data/body_modifications/` 4 件：`mut_iron_skin`、`organ_second_heart`、`prosthetic_left_leg`、`prosthetic_right_arm` |
| 效果 | 部位最大生命、受伤倍率、状态抗性、机械肢体（移速/跳跃） |
| 安装 | 医疗终端 + 医疗等级 + 本体 + 材料；失败率 `install_risk`；术后虚弱 1 回合 |
| 问题 | 全是被动数值，没有「能力」；没有电力/冷却/主动技能；和装备/技能不联动，build 深度不足 |

---

## 2. CDDA CBM 调研（可借鉴的机制）

CDDA 的 CBM 体系由四件事组成：

1. **安装位置与容量**：按身体部位（头/眼/躯干/手臂/腿）占位，部分 CBM 占多个位置；不能乱装。
2. **仿生电力（kJ）**：所有主动 CBM 消耗电力；被动 CBM 常开也耗电（低功耗）；电力由「电力储存 CBM + 发电 CBM（代谢/太阳能/关节摩擦）+ 外部充电」提供。
3. **主动/被动/切换**：被动常驻；主动有冷却和耗电；切换类（如单分子刃）开启后持续耗电。
4. **安装风险**：需要麻醉、医疗技能、手术环境；失败会造成伤害/感染/残废，取回 CBM 也要手术。

CDDA 里适合本作的 CBM（按可行性）：

| CBM | 类型 | 效果 | 本作可行性 |
|---|---|---|---|
| 皮下合金板 / 碳纤维层 | 被动 | 护甲/减伤 | ✅ 现成 `damage_multiplier` |
| 钛合金骨骼 | 被动 | 负重、近战 | ✅ 负重/近战字段现成 |
| 关节伺服 | 被动 | 移速 | ✅ `limb_speed_multiplier` 现成 |
| 肌纤维强化 | 被动 | 近战/投掷 | ✅ 近战伤害现成 |
| 目标锁定系统 | 被动 | 散布/后坐/开镜 | ✅ 走 `SkillEffectService`/武器属性 |
| 血液过滤 | 被动 | 毒/流血抗性 | ✅ `status_resistance` 现成 |
| 仿生眼 / 夜视 | 被动 | 低光视野 | ⚠️ 需要后处理/环境光开关 |
| 整合工具组 | 被动 | 自带螺丝刀/扳手 | ✅ 工具品质系统现成 |
| 电力储存 | 被动 | +容量 | ✅ 新字段 |
| **肾上腺素泵** | 主动 | 短时无限体力/近战增强，之后疲劳 | ✅ 体力系统现成 |
| **指尖激光** | 主动 | 远程低伤高精度攻击 | ✅ 复用投射物 |
| **光学隐身** | 主动 | 短时隐身，攻击破隐 | ⚠️ `EnemyPerception` 现成，需加隐藏判定 |
| **单分子刃** | 切换 | 手臂弹出近战武器 | ⚠️ 需要「临时武器」注入 |
| **冲击波发生器** | 主动 | 360° 击退/硬直 | ✅ 范围伤害/击退现成 |
| **定向 EMP** | 主动 | 瘫痪机械敌人 | ✅ `emp` 状态 + `EnemyData.is_mechanical()` 现成 |
| 时间膨胀 | 主动 | 短时慢动作 | ❌ 没有时间缩放，需改 AI/弹道，不建议先做 |
| 遥控单元 | 主动 | 黑入机器人/炮塔 | ❌ 需要敌对阵营控制，后期 |

---

## 3. 推荐 CBM 清单（第一版 14 个）

### 被动（8）

| id | 名称 | 部位 | 效果 | 代价 |
|---|---|---|---|---|
| `cbm_subdermal_plating` | 皮下合金板 | 躯干 | 全身减伤 8%，胸部生命 +10 | 重量 +2kg，医疗 2 |
| `cbm_skeletal_bracing` | 钛合金骨骼 | 躯干 | 负重 +15kg，近战 +10% | 移速 −3%，医疗 3 |
| `cbm_joint_servo` | 关节伺服 | 腿 | 移速 +8%，跳跃 +10% | 体力消耗 +5%，医疗 2 |
| `cbm_muscle_aug` | 肌纤维强化 | 手臂 | 近战 +15%，投掷 +20% | 体力消耗 +8%，医疗 3 |
| `cbm_targeting` | 目标锁定 | 头 | 散布 −12%，后坐 −10%，开镜 +10% | 无（耗电 5W） |
| `cbm_blood_filter` | 血液过滤 | 躯干 | 毒/流血抗性 50%，缓慢解毒 | 医疗 3 |
| `cbm_night_vision` | 仿生夜视 | 眼 | 暗处可视（环境光下限） | 耗电 10W |
| `cbm_toolset` | 整合工具组 | 手臂 | 自带螺丝刀/扳手/钳子品质 1 | 医疗 2，占手臂位 |

### 主动（6）

| id | 名称 | 部位 | 效果 | 耗电 | 冷却 | 代价 |
|---|---|---|---:|---:|---|
| `cbm_adrenaline` | 肾上腺素泵 | 躯干 | 8 秒：体力不消耗、近战 +20% | 20 kJ | 60s | 结束后虚弱 6 秒（体力 −50%） |
| `cbm_finger_laser` | 指尖激光 | 手臂 | 发射 18 伤害激光（穿甲 2） | 8 kJ/发 | 1s | 需要瞄准，弹道可见 |
| `cbm_cloaking` | 光学隐身 | 躯干 | 6 秒隐身，开枪/受伤破隐 | 40 kJ | 90s | 移速 −20% |
| `cbm_monoblade` | 单分子刃 | 手臂 | 切换：手臂刀刃 35 伤害、穿甲 5 | 30 kJ + 1 kJ/s | 5s | 占用手臂位，不能持枪 |
| `cbm_shockwave` | 冲击波 | 躯干 | 3 米 360° 击退 + 1.5 秒硬直 | 35 kJ | 30s | 自己也被击退 1 米 |
| `cbm_directional_emp` | 定向 EMP | 手臂 | 8 米锥形，机械敌人瘫痪 4 秒 | 45 kJ | 45s | 对生物无效，耗电大 |

> 时间膨胀、遥控单元留到下一阶段；夜视需要画面后处理，放 P2。

---

## 4. 主动技能详细设计

统一的「主动 CBM」规则：

- **输入**：`V` 打开仿生列表，数字键激活；或每个 CBM 绑一个快捷键（HUD 显示）。
- **资源**：仿生电力（kJ），上限由「电力储存」CBM 决定（基础 50 kJ，每级 +50）。
- **冷却**：每个 CBM 独立冷却，HUD 显示图标/进度/电量。
- **代价**：全部有明确负面（虚弱、移速、占位、破隐），不做纯收益。
- **安装**：医疗终端 + 医疗 2~5 + 麻醉剂（新物品）+ 材料；失败率 10~25%，失败受伤/术后虚弱；**主动 CBM 必须医疗 3 以上**。

### 4.1 肾上腺素泵（最优先）
- 8 秒内：体力不消耗、近战伤害 +20%、移速 +5%。
- 结束：虚弱 6 秒（体力上限 −50%、散布 +20%）。
- 耗电 20 kJ / 冷却 60 秒。
- 实现：`Player` 体力字段 + `StatusEffect` 临时修正，最简单、手感最明显。

### 4.2 指尖激光
- 12 米内命中，18 伤害、穿甲 2、无声；每发 8 kJ，1 秒冷却。
- 实现：复用 `GunfireService.spawn_projectile` 或射线；不需要新武器。

### 4.3 光学隐身
- 6 秒：`EnemyPerception` 看不到你；开枪/受伤立即解除。
- 移速 −20%；40 kJ / 90 秒。
- 实现：玩家加 `stealth` 标记，`EnemyPerception.can_see_player()` 读取。

### 4.4 单分子刃
- 切换后手臂弹出刀刃：35 伤害、穿甲 5、攻击间隔 0.6s；开启时 1 kJ/s，不能持枪。
- 实现：给 `WeaponController` 注入临时近战武器（或单独「CBM 武器」槽）。

### 4.5 冲击波
- 3 米内敌人击退 4 米 + 硬直 1.5 秒；自己后退 1 米。
- 35 kJ / 30 秒；对机械伤害减半。
- 实现：范围查询 + `take_damage_typed` + 击退速度。

### 4.6 定向 EMP
- 8 米 60° 锥形：机械敌人瘫痪 4 秒（`emp` 状态），生物无效。
- 45 kJ / 45 秒。
- 实现：`EnemyData.is_mechanical()` + 现有 `emp` 效果。

---

## 5. 框架改造

### 5.1 数据
把 `BodyModifierData` 升级为 CBM 数据（保留旧字段兼容）：

```gdscript
enum BionicSlot { HEAD, EYES, TORSO, ARM_L, ARM_R, LEG_L, LEG_R, INTERNAL }
@export var bionic_slot: BionicSlot = BionicSlot.TORSO
@export var power_capacity_kj: float = 0.0      # 电力储存类
@export var passive_drain_w: float = 0.0        # 常开耗电
@export var active_ability_id: String = ""      # 主动技能 id
@export var active_power_cost_kj: float = 0.0
@export var active_cooldown_s: float = 0.0
@export var active_duration_s: float = 0.0
@export var active_hotkey: int = -1
@export var install_anesthetic: bool = true
```

### 5.2 玩家状态
`Player`: `bionic_power_kj` / `bionic_capacity_kj`；基地医疗终端充电（消耗电池）；HUD 电力条 + 主动冷却图标。

### 5.3 安装/卸下
- 医疗终端：显示 CBM 槽位占用、电力需求、主动技能说明；同槽已装则需先卸。
- 失败：受伤 + 术后虚弱；卸下：手术等级要求，CBM 本体退回（可能损坏）。

### 5.4 存档
`Profile.body_modifications` 已有 id 列表；新增 `bionic_power_kj`、`bionic_capacity_kj` 存 Profile；兼容旧档（默认 50/0）。

---

## 6. 现有 4 件改造的迁移

| 旧物品 | 新 CBM | 处理 |
|---|---|---|
| `mut_iron_skin`（铁皮） | `cbm_subdermal_plating` 皮下合金板 | 直接改名 + 补部位/耗电字段，旧档 id 做别名映射 |
| `organ_second_heart`（第二心脏） | `cbm_secondary_heart` 辅助心脏（被动：流血抗性 40%、胸部生命 +20） | 归为 ORGAN→CYBERWARE 混合，保留器官风味 |
| `prosthetic_left_leg`（机械左腿） | `cbm_joint_servo` 关节伺服 | 改为腿部 CBM：移速 +8%、跳跃 +10%，可装两条腿 |
| `prosthetic_right_arm`（机械右臂） | `cbm_hydraulic_arm` 液压臂（被动近战 +12%，可换装工具组） | 手臂 CBM |

旧档 id 通过 `ContentRegistry` 别名或读档迁移映射到新 id，避免坏档。

---

## 7. 分期

| 阶段 | 内容 |
|---|---|
| P1 | 电力框架 + 被动 CBM（4 个）+ 肾上腺素泵；医疗终端 UI |
| P2 | 指尖激光、冲击波、光学隐身；HUD 冷却 |
| P3 | 单分子刃、定向 EMP、夜视；旧 4 件迁移 |
| P4 | 时间膨胀、遥控单元（需要 AI/时间系统支持） |

---

## 8. 待拍板

1. **电力模型**：基地充电（简单）／靠电池物品（CDDA 味）／两者都要？
2. **安装代价**：保留现有失败率 + 术后虚弱，还是加「麻醉剂/手术包」消耗？
3. **主动技能输入**：`V` 列表 + 数字键，还是每个 CBM 独立快捷键？
4. **部位限制**：严格执行「一部位一个 CBM」，还是允许内部 CBM 多装（电力储存）？
5. **先做哪些**：建议 P1 的 5 个（电力 + 4 被动 + 肾上腺素），验证框架后再铺主动。
