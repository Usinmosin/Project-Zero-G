# weapon_controller 拆分方案

> 目标：把 1043 行的 `scripts/entities/weapon_controller.gd` 拆成“门面 + 组件 + 共享上下文”，
> 同时保持现有 51 套测试和 HUD/Player/GameState 的调用不变。
> 原则：**先加兼容层，再搬逻辑；每一步都能单独跑全量。**

---

## 1. 现状盘点

### 1.1 控制器里实际混了几件事

| 行范围 | 职责 | 说明 |
|---:|---|---|
| 1–56 | 信号、槽位、当前武器、状态机、瞄准状态、节点引用 | 状态全堆在控制器字段上 |
| 59–164 | `_ready` 初始化、输入轮询（开火/换弹/B 键） | 输入和业务混在 `_process` |
| 166–242 | 右键瞄准、FOV 过渡、阻挡判断 | 依赖 Settings / UiState / Camera |
| 244–349 | 1~0 快捷键、绑定/自动分配 | 纯槽位逻辑 |
| 351–458 | 切枪、两段式换弹续接、视觉/弹药刷新 | 切枪要协调换弹/瞄准/视图 |
| 460–537 | 对外查询、弹种查询/切换 | 弹种逻辑大部分已在 `WeaponAmmoService` |
| 540–596 | 射击模式列表/切换/有效模式 | 纯数据逻辑，可独立 |
| 599–670 | 开火/近战/后坐/拉栓/抛壳/弹丸包装 | 真正实现在 `WeaponFireControl` |
| 673–855 | 普通/两段式/逐发换弹、进度 | 状态机在 `WeaponReloadControl` / `WeaponPerRoundControl`，但计时器和 `_state` 在控制器 |
| 857–1032 | 丢弃、拾取、装备、卸下、取走槽位 | 槽位 + 背包 + 掉落物 |
| 1035–1043 | 黑肢/累赘修正 | 玩家身体状态 |

### 1.2 已有组件（但都在反向读控制器的私有字段）

| 文件 | 行数 | 现状 |
|---|---:|---|
| `weapon_fire_control.gd` | 197 | 开火/近战/后坐/弹丸；20+ 处 `_c._xxx` |
| `weapon_reload_control.gd` | 120 | 普通/两段式；直接写 `_c._state`、`_c._reload_timer` |
| `weapon_per_round_control.gd` | 124 | 逐发装填；同样读写控制器字段 |
| `weapon_reload_service.gd` | 40 | 纯计算，已解耦 |
| `weapon_ammo_service.gd` | 77 | 纯计算，已解耦 |
| `weapon_view.gd` | 344 | 表现层，接口清楚 |
| `weapon_sway.gd` | 148 | 表现层 |

### 1.3 外部调用面

脚本里真正依赖控制器的地方不多：

- `Player`：`drop_current_weapon()`、`try_pickup_weapon()`
- `GameState.sync_from_world()`：直接读 `_slots` 同步存档
- `HUD`：`ammo_changed` / `weapon_changed` / `fire_mode_changed`、`get_reload_progress()`、`get_current_weapon()`、`get_owned_compatible_ammo_ids()`、`get_selected_ammo_name()`、`count_inventory_ammo()`、`change_ammo_type()`、`get_fire_mode_display_name()`、`get_current_reserve_ammo()`
- `SkillSystem`：通过 `weapon_controller` 组找节点，读当前武器经验相关

### 1.4 测试对内部字段的依赖（关键约束）

测试里大量直接摸私有字段/方法：

| 成员 | 测试引用次数 |
|---|---:|
| `_slots` | 45 |
| `_current_state` | 44 |
| `_switch_to` | 29 |
| `_try_reload` | 16 |
| `get_reload_progress` | 11 |
| `_current_data` | 11 |
| `_try_fire` | 10 |
| `_reload_timer` | 10 |
| `_fire_cooldown` | 9 |
| `_state` | 8 |
| `_current_index` | 7 |
| `_reload_player` / `_shell_drop_player` / `_bolt_player` | 6 |
| `_update_aim_fov` / `_reload_anim_or_empty` / `_cancel_per_round_reload` | 5 |
| `_camera` / `_recoil` / `_weapon_view` / `_process` / `_finish_reload` / `_stage_*` | 12 |

**结论**：不能直接把这些字段搬走；必须保留同名转发属性/包装方法，否则 51 套里至少 `ads`、`fire_mode`、`reload`、`reload_bar`、`per_round`、`weapon_ammo`、`feel`、`damage_durability`、`drag`、`crafting_workbench`、`equipment_layers`、`inventory_ui` 会一起挂。

### 1.5 场景结构

`player.tscn`：

```text
Player
├── Head/Camera3D
│   └── MuzzlePoint
├── WeaponController        (Node3D, group weapon_controller)
│   ├── ShootPlayer
│   ├── ShellDropPlayer
│   ├── ReloadPlayer
│   └── BoltPlayer
├── RecoilComponent
├── Inventory
└── ...
```

`weapon_view` 和 `projectiles` 通过组查找，不在控制器子节点里。

---

## 2. 目标结构

```text
WeaponController (门面，约 250–350 行)
├── WeaponContext          (RefCounted，共享引用 + 当前武器快照)
├── WeaponLoadout         (Node，槽位/切枪/快捷键/拾取/装备/丢弃)
├── WeaponAimControl      (Node，瞄准/FOV/阻挡)
├── WeaponReloadCoordinator (Node，换弹总控 + 计时 + 进度)
│   ├── WeaponReloadControl
│   └── WeaponPerRoundControl
├── WeaponFireControl     (Node，开火/近战/后坐/弹丸)
├── WeaponFireModeService (static，模式列表/切换)
├── WeaponFeedback        (Node，换弹/拉栓/抛壳音效 + 视图动作)
└── WeaponAttachmentView  (Node，配件覆盖层 + 换弹种刷新)
```

### 2.1 `WeaponContext`（`scripts/entities/weapon/weapon_context.gd`）

不继承 Node，纯引用容器：

```gdscript
class_name WeaponContext
var owner_body: Node3D
var camera: Camera3D
var muzzle: Marker3D
var weapon_view: Node
var projectiles: Node3D
var recoil: Node
var shoot_player: AudioStreamPlayer
var shell_drop_player: AudioStreamPlayer
var reload_player: AudioStreamPlayer
var bolt_player: AudioStreamPlayer
var inventory: Inventory
var data: WeaponData
var state: WeaponState
var aiming: bool

func limb_penalties() -> Dictionary
func encumbrance_spread_multiplier() -> float
func capacity() -> int
func set_weapon(data, state) -> void
```

好处：`WeaponFireControl` / 换弹组件不再写 `_c._current_state`，可以脱离场景做单元测试，也避免新组件继续复制“反向访问控制器”。

### 2.2 `WeaponLoadout`

职责：槽位是唯一真相。

```gdscript
var slots: Array[ItemStack]
var current_index: int
signal weapon_activated(stack: ItemStack)
signal weapon_cleared
signal loadout_changed
signal hotkeys_changed

func switch_to(index) -> bool
func switch_by_hotkey(hotkey) -> bool
func set_hotkey(index, hotkey)
func ensure_default_hotkeys()
func try_pickup(stack) -> bool
func equip_from_backpack(stack) -> bool
func unequip_to_backpack(index) -> bool
func take_slot(index) -> ItemStack
func slot_for(data: WeaponData, allow_replace: bool) -> int
```

- `drop_current_weapon` 的“生成掉落物”放 `WeaponDropService`（或留在门面），Loadout 只负责取走槽位。
- 兼容：控制器 `_slots` 用 getter 返回 `_loadout.slots`；`_switch_to()` 转发；`_current_index` 转发。

### 2.3 `WeaponAimControl`

```gdscript
signal aim_changed(active)
func tick(delta)
func set_aiming(active)
func toggle_aim()
func is_aiming() -> bool
func target_fov() -> float
func base_fov() -> float
```

- 读 `Settings.aim_mode`、`UiState.is_open()`、鼠标捕获、当前武器是否近战。
- FOV 插值只改 Camera，不碰武器状态。
- 兼容：`is_aiming()` / `set_aiming()` / `toggle_aim()` / `get_base_fov()` / `_update_aim_fov()` 在门面转发。

### 2.4 `WeaponFireModeService`（static）

```gdscript
static func available_modes(wd: WeaponData) -> Array[int]
static func ensure_mode(wd, state) -> void
static func effective(wd, state) -> int
static func toggle(wd, state) -> bool
static func display_name(wd, state) -> String
```

- 模式列表只由 `WeaponData` 决定，有效模式继续走 `AttachmentService`。
- 这样以后加 burst / 三连发只改服务和 `WeaponData` 字段。
- 兼容：控制器 `get_available_fire_modes()` / `toggle_fire_mode()` / `get_effective_fire_mode()` / `get_fire_mode_display_name()` 转发。

### 2.5 `WeaponReloadCoordinator`

职责：换弹总控，持有计时器和“正在换弹”状态。

```gdscript
signal reload_started(mode)
signal reload_finished
func try_reload()
func tick(delta)
func progress() -> Dictionary
func is_reloading() -> bool
func cancel_on_switch()
func stash_stage()
func resume()
func finish_now()
```

- 内部按 `WeaponReloadService.should_load_per_round()` 分派给 `WeaponReloadControl` / `WeaponPerRoundControl`。
- 原来散在控制器里的 `_state`、`_reload_timer`、`_reload_is_two_stage` 收进来。
- 兼容：门面用属性转发 `_state` / `_reload_timer` / `_reload_is_two_stage`；`_try_reload` / `_advance_reload` / `_finish_reload` / `_stage_*` 保留包装。

### 2.6 `WeaponFeedback`

职责：所有“表现副作用”：

- 换弹音效 / 逐发音效 / 拉栓延迟 / 抛壳延迟
- `weapon_view.play_reload/play_idle/play_fire`
- 收到 `reload_started/finished`、`shot_fired` 后播放

好处：以后换音频库/加动画事件只需要改这一个组件，不碰逻辑。

### 2.7 `WeaponAttachmentView`

职责：

- 安装/卸载后刷 `set_handling`、`set_attachment_visuals`
- 触发 HUD 弹匣刷新
- 兼容 `on_attachments_changed()` / `_refresh_attachment_overlay()`

### 2.8 拆分后规模预估

| 文件 | 预估行数 |
|---|---:|
| `weapon_controller.gd`（门面） | 250–350 |
| `weapon_loadout.gd` | 250–300 |
| `weapon_reload_coordinator.gd` | 200–250 |
| `weapon_fire_control.gd` | 150–200 |
| `weapon_aim_control.gd` | 80–120 |
| `weapon_feedback.gd` | 80–120 |
| `weapon_context.gd` | 80–100 |
| `weapon_attachment_view.gd` | 60–80 |
| `weapon_fire_mode_service.gd` | 50–60 |
| 已有 `weapon_reload_control.gd` / `weapon_per_round_control.gd` | 各 100–130 |

---

## 3. 兼容层设计（保证测试和外部调用不炸）

门面保留以下成员，全部转发到组件：

```gdscript
# 状态
var _slots: Array[ItemStack]            # get -> _loadout.slots
var _current_index: int                 # get/set -> _loadout.current_index
var _current_data: WeaponData           # get -> _context.data
var _current_state: WeaponState         # get -> _context.state
var _state: int                         # get/set -> _reload.state
var _reload_timer: float                # get/set -> _reload.timer
var _reload_is_two_stage: bool          # get/set -> _reload.two_stage
var _fire_cooldown: float               # get/set -> _fire.cooldown
var _aiming: bool                       # get -> _aim.aiming
var _weapon_view / _recoil / _camera / _projectiles
var _reload_player / _shell_drop_player / _bolt_player / _shoot_player

# 方法
func _switch_to(index) -> void
func _try_fire() -> void
func _try_reload() -> void
func _update_aim_fov(delta) -> void
func _play_reload_sound() -> void
func _finish_reload() -> void
func _stage_one_time() / _stage_two_time()
func _reload_anim_or_empty(anim)
func _cancel_per_round_reload()
func _process(delta) / _unhandled_input(event)
enum State { IDLE, RELOADING }          # 保留，测试会用
```

GDScript 的 `get`/`set` 属性可以直接写同名 `_slots` 吗？成员名不能和属性同名；做法是：

- 组件字段改名（如 `slots`），门面定义 `var _slots` 属性 getter 返回组件数组；
- 或者门面保留真实字段，组件通过 `setup(controller, context)` 只读；
- 推荐前者：门面只做转发，唯一真相在组件。

测试里 `wc._slots[0] = stack` 这种**原地修改数组**通过 getter 返回同一数组仍然生效；`_current_index` / `_state` / `_reload_timer` / `_fire_cooldown` 有整体赋值，需要 setter 转发（已在测试里确认，`_slots` 没有整体赋值）。

---

## 4. 迁移步骤（每一步都可单独验收）

### 第 0 步：基线

- 当前：**51 套件 / 1148 项通过**
- 记录：`ads` / `fire_mode` / `reload` / `reload_bar` / `per_round` / `weapon_ammo` / `feel` / `damage_durability` / `drag` / `crafting_workbench` / `equipment_layers` / `inventory_ui`

### 第 1 步：引入 `WeaponContext`

- 控制器 `_ready` 创建 context，填入现有引用和当前武器。
- 现有三个 control 的 `setup(controller)` 增加第二参数 `context`，内部逐步用 `context` 替代 `_c._xxx`。
- 不改任何行为、不改字段位置。
- 验收：全量。

### 第 2 步：拆 `WeaponAimControl` + `WeaponFireModeService`

- 把 166–242、540–596 搬走。
- 门面保留包装。
- 验收：`ads` / `fire_mode` / `keybind` / 全量。

### 第 3 步：拆 `WeaponLoadout`

- 搬 244–349、351–458、857–1032 的槽位部分（丢弃的掉落物生成留在门面/服务）。
- `game_state.sync_from_world()` 继续通过 `_slots` 属性工作。
- 验收：`drag` / `inventory_ui` / `crafting_workbench` / `equipment_layers` / `weapon_ammo` / 全量。

### 第 4 步：拆 `WeaponReloadCoordinator`

- 搬 673–855，合并 `_state` / `_reload_timer` / `_reload_is_two_stage`。
- `WeaponReloadControl` / `WeaponPerRoundControl` 改为只依赖 context + coordinator，不再写控制器字段。
- 验收：`reload` / `reload_bar` / `per_round` / `weapon_ammo` / `inventory_ui` / 全量。

### 第 5 步：清理 `WeaponFireControl` + 新增 `WeaponFeedback`

- `WeaponFireControl` 只保留弹道/伤害/后坐计算，改用 context。
- 音效、拉栓、抛壳、视图动作搬到 `WeaponFeedback`。
- 验收：`feel` / `damage_durability` / `fire_mode` / `weapon_ammo` / 全量。

### 第 6 步：收尾

- `WeaponAttachmentView` 从门面搬走配件刷新。
- 门面只保留：组件组装、信号转发、输入路由、公共查询。
- 目标行数：**≤ 350 行**。
- 更新本文件与主文档的模块表。

### 工作量与风险

| 步骤 | 风险 | 说明 |
|---|---|---|
| 1. Context | 低 | 只加引用，不改行为 |
| 2. Aim + FireMode | 低 | 逻辑独立，套件明确 |
| 3. Loadout | 中 | 槽位/拾取/存档同步，测试依赖最多 |
| 4. Reload Coordinator | 中高 | 两段式/逐发/切枪续接，状态最多 |
| 5. FireControl + Feedback | 中 | 开火/后坐/音效顺序敏感 |
| 6. 收尾/删兼容层 | 低 | 最后再做 |

建议每步单独提交，提交信息写清“行为不变 + 套件通过”，方便回滚。

---

## 5. 新功能应该加在哪

| 新功能 | 落点 |
|---|---|
| 新枪型/新槽位（下挂、双持） | `WeaponLoadout.slot_for()` + `WeaponData` 配置 |
| 新换弹方式（弹匣+膛内一发、弹链） | `WeaponReloadCoordinator` + 新的 reload strategy |
| 新射击模式（三连发、点射） | `WeaponFireModeService` + `WeaponData` 标志 + `WeaponFireControl` 的 shots 计算 |
| 新瞄准方式（倍镜分划、热成像） | `WeaponAimControl` + `WeaponView` 叠加层 |
| 新弹种行为（独头弹/龙息） | `WeaponAmmoService` / `AmmoData` + `GunfireService` |
| 新配件影响手感 | `AttachmentService` + `WeaponFeedback`/`WeaponAttachmentView` |
| 新武器动作（下挂榴弹、刺刀） | `WeaponFireControl` 的子动作，不要让门面长 if/else |
| 新的受伤/累赘修正 | `WeaponContext.limb_penalties()` / `encumbrance_spread_multiplier()` |

---

## 6. 风险与规避

1. **测试直接摸私有字段** → 保留转发属性和包装方法；迁移完成后再单独改测试。
2. **信号顺序** → `weapon_changed` / `ammo_changed` 的发射顺序不能变，HUD 依赖。
3. **切枪时的换弹续接** → 两段式 `reload_stage` 存在 `WeaponState` 里，协调器只搬计时器，不复制状态。
4. **`_ready` 的 deferred 切枪**（先 0 再 2） → 保持在门面，Loadout 只提供 `switch_to`。
5. **`WeaponState` 存档字段** → 任何拆分都不新增持久字段；需要新字段时走 Profile/SaveSystem 迁移。
6. **组件生命周期** → 组件作为控制器子节点创建，随场景释放；不要用 autoload。
7. **性能** → context 在 `_ready` 填充一次；不要每帧 `get_first_node_in_group`。

---

## 7. 验收清单

- [ ] 全量 51 套件 / 1148 项保持通过
- [ ] `weapon_controller.gd` ≤ 350 行
- [ ] 控制器里不再出现 `_current_state.magazine_ammo` 这类业务写入
- [ ] 组件不再访问 `_c._xxx`（除兼容层）
- [ ] `HUD` / `Player` / `GameState` 不改调用
- [ ] 新增功能只改对应组件 + 数据，不需要在 1000 行文件里找位置

---

## 8. 实施进度（2026-11-22）

- [x] 第 1 步：`WeaponContext` + 控制组件 `setup(controller, context)`（`4631fa3`）
- [x] 第 2 步：`WeaponAimControl` + `WeaponFireModeService`（`4631fa3`）
- [x] 第 3 步：`WeaponLoadout`（槽位/切枪/快捷键/拾取/装备/卸下，`2af4e31`）
- [x] 第 4 步：`WeaponReloadCoordinator`（普通/两段式/逐发总控，`b7a4d4d`）
- [x] 第 5 步：`WeaponFireControl` 改用 context + `WeaponFeedback`（`2009777`）
- [x] 第 6 步：`WeaponAttachmentView`（`2009777`）
- [x] 附加：`WeaponActivation`（切枪激活/视图/HUD）、`WeaponAmmoControl`（弹种）、`WeaponInputControl`（输入，`91e3b20`）

当前：`weapon_controller.gd` **1043 → 655 行**；全量 **51 套件 / 1148 项通过**。

### 为什么还没到 350 行

门面里剩下的大部分是**兼容层**，不是业务逻辑：

- 测试直接调用 `_switch_to` / `_try_reload` / `_state` / `_reload_timer` / `_slots` / `_current_state`；
- HUD/Player/GameState 仍走旧公共方法。

要压到 350 行需要先改测试到公开 API（约 30 个调用点、60+ 个文件），再删包装属性和方法。
在那之前保持 655 行、行为不变更安全；新功能已经可以只改对应组件。

