# Mod 支持规划

> 状态：**P10-A / P10-B 已实现（ContentRegistry 覆盖物品/敌人/地图/NPC/掉落/装备布局；基地地图列表与刷怪池走注册表）；ModLoader/内容包尚未实现**。
> 当前版本的“加内容”方式见 `docs/开发参考/物品与武器TRES.md`，注册表规则见 `docs/ContentRegistry 与命名空间.md`。

---

## 1. 目标

让玩家用**和官方一样的数据流程**扩展游戏：

- 新地图（任意场景 + MapData）
- 新武器（WeaponData + SpriteFrames + 音效 + 子弹）
- 新敌人（EnemyData + 装备 + 掉落表；数据驱动行为）
- 新物品 / 弹药 / 装备 / 掉落表
- 可选：新的敌人行为状态（需要脚本，属于“受信任 Mod”）

非目标（至少第一阶段不做）：
- 任意脚本沙箱（Godot 的 GDScript 无法安全沙箱）
- 运行时替换核心 UI / 作弊式修改
- 联机同步的 Mod 一致性校验

---

## 2. 当前架构的阻塞点

| 阻塞点 | 现状 | 目标 |
|---|---|---|
| 内容发现 | `ContentRegistry` 已扫描核心 `data/items`、`data/weapons`（v1.19 起直接调用，不再有门面） | 增加 Mod 内容包扫描（`user://mods`） |
| id 冲突 | 已有 `core:` 命名空间 + 短 id 别名；重复短 id 会变歧义 | Mod 使用 `modid:` 前缀，冲突报告 |
| 加载顺序 | 无 | manifest 依赖 + 显式 load order |
| 导出后只读 | `res://` 不可写，Mod 没法放进去 | `user://mods/` + `.pck` 挂载 |
| 存档 | 已写完整 item_id（`core:xxx`），旧短 id 可读 | 未知 id 用占位物保留，不崩档 |
| 地图/敌人列表 | 基地地图列表扫 `data/maps` | 从 registry 取，支持 Mod 地图 |
| 数据校验 | 运行时 null 才报错 | 启动时校验 + Mod 管理器显示错误 |
| 安全 | 无 | 数据包白名单字段；脚本 Mod 明确提示风险 |

---

## 3. 内容包格式（提议）

### 3.1 目录/打包

两种形态，加载后等价：

```
user://mods/my_mod/
├── mod.json
├── data/items/*.tres
├── data/weapons/*.tres
├── data/enemies/*.tres
├── data/maps/*.tres
├── scenes/maps/*.tscn
└── ...
```

或打成 `my_mod.pck`（推荐发布形态，避免散文件被误改）。开发期也允许 `res://mods/<id>/` 方便调试。

### 3.2 mod.json

```json
{
  "id": "my_mod",
  "name": "My Mod",
  "version": "1.0.0",
  "game_version": ">=1.9",
  "content_api": 1,
  "type": "data",
  "load_after": ["core"],
  "dependencies": [],
  "content": {
	"items": "data/items",
	"weapons": "data/weapons",
	"enemies": "data/enemies",
	"maps": "data/maps",
	"loot": "data/loot",
	"equipment": "data/equipment"
  },
  "entry_scene": ""
}
```

- `type`: `data`（只数据）或 `scripted`（含 GDScript，需用户确认）
- `content_api`: 内容 schema 版本，加载器据此做兼容/迁移
- `load_after` / `dependencies`: 决定注册顺序
- `entry_scene`: 可选，Mod 自己的入口（例如 Mod 管理器预览）

### 3.3 命名空间

- 核心内容：`core:item_id`（注册时自动加，旧档裸 id 视为 `core:`）
- Mod 内容：`<mod_id>:item_id`，禁止冒号出现在原始 id 里
- 跨 Mod 引用：写完整 id；同 Mod 内可写短 id，加载器自动补前缀
- 冲突策略：核心 id 不允许覆盖；Mod 之间同 id 默认报错，manifest 显式 `override` 才允许

---

## 4. 运行时架构（分阶段）

### 4.1 ModLoader（新的 Autoload，排在 SceneManager 之后）

职责：

1. 扫描 `user://mods/*/mod.json` 与 `user://mods/*.pck`（以及开发期 `res://mods/`）
2. 读 manifest，做版本/依赖/加载顺序校验
3. `.pck` 用 `ProjectSettings.load_resource_pack(path, false)` 挂载（不覆盖核心文件）
4. 把每个 Mod 的“内容根目录”交给 ContentRegistry
5. 收集错误，写入日志 + 暴露给 Mod 管理器 UI；**单个 Mod 失败不影响游戏启动**

### 4.2 ContentRegistry（替代/包裹 ItemDatabase）

统一注册表：

```
items:   {full_id: ItemData}
weapons: {full_id: WeaponData}
enemies: {full_id: EnemyData}
maps:    {full_id: MapData}
loot:    {full_id: LootTableData}
equipment_layouts: {full_id: EquipmentLayoutData}
```

接口（提议）：

```gdscript
register_item(data: ItemData, namespace: String) -> Error
get_item(id: String) -> ItemData          # 兼容裸 id -> core:
resolve_id(id: String) -> String          # 短 id + 当前 Mod 上下文 -> 完整 id
all_maps() -> Array[MapData]
validate() -> Array[String]               # 启动校验错误列表
```

统一入口是 `ContentRegistry.get_item(id)`（先查完整 id，再查 `core:`），存量代码/存档已迁到 `core:` 命名空间。

### 4.3 加载顺序

```
core -> 依赖链（拓扑排序） -> 其余按 manifest 声明 -> 未声明按 id 字典序
```
每个 Mod 注册时记录来源；加载器输出“谁覆盖了谁”。

---

## 5. 存档兼容

这是 Mod 支持最容易翻车的地方：

1. 新存档写入**完整 id**；旧存档裸 id 读成 `core:`
2. 加载时遇到未知 id（Mod 被移除/改名）：
   - 不要丢物品、不要让 `SaveSystem` 报错退出
   - 生成 `UnknownItem` 占位（保留原始 id、数量、weapon_state），UI 显示“缺失：modid:xxx”
   - 允许玩家在基地丢弃/删除占位物
3. 删除 Mod 前提示：存档里有 N 件该 Mod 物品
4. `Profile.VERSION` 每次内容 schema 变更 +1，迁移函数单独放 `scripts/services/save_migrations.gd`（规划）
5. 写入用临时文件 + 重命名（原子写），并保留最近 3 个备份（规划）

---

## 6. 各类内容的 Mod 规则

### 6.1 地图

- 一个 Mod 地图 = `MapData.tres` + 场景（可含模型/灯光/刷怪点/撤离点）
- 场景内约定：
  - Marker3D 加入 `enemy_spawn` 组 → 动态刷怪
  - 撤离点用 `extraction_zone.tscn`
  - 玩家出生点 Marker3D 加入 `player_spawn` 组（规划）
- 基地地图列表从 ContentRegistry 取，按 `min_level` 判断是否可进入；`unlocked_maps` 是旧档兼容字段，不再参与硬解锁
- Mod 地图不能覆盖核心地图 id；新地图 id 带 Mod 前缀

### 6.2 武器

- `WeaponData` + `SpriteFrames(idle/fire/reload)` + 音效 + 子弹场景
- 校验：
  - `weapon_class` 合法（LONG/SHORT/MELEE）
  - `caliber` 有对应 AmmoData
  - `projectile_scene` 存在；缺失时回退到核心 `projectile.tscn` 并警告
  - `max_stack == 1`
- 武器动画规则与官方一致（fire 重播 / reload 按 reload_time 缩放）
- Mod 武器不能引用核心未公开的资源路径？第一阶段允许，文档给白名单

### 6.3 敌人

- 数据型：`EnemyData` + 装备 + 掉落表 + 颜色 → 直接用现成状态机
- 脚本型：新增 `EnemyState` 子类 + `behavior_id` 扩展点（需要脚本 Mod）
  - `EnemyData.behavior` 现在是枚举；规划加 `behavior_id: StringName`，注册表映射到状态集合
  - 加载器只允许 `type: scripted` 的 Mod 注册新行为
- 敌人模型：现在统一胶囊 + 颜色；规划支持 `visual_scene: PackedScene`（替换 MeshInstance3D 子节点）
- `EnemyData.enemy_scene` 可在 MapData 指定，Mod 可以带自己的敌人场景

### 6.4 物品 / 装备 / 掉落

- 与 `docs/开发参考/物品与武器TRES.md` 完全一致
- Mod 物品 id 自动加前缀；UI 显示原名
- 掉落表条目引用 Mod 物品时写完整 id（或同 Mod 短 id）

---

## 7. 安全与信任

Godot 的 `.pck` 可以包含 GDScript，加载即执行，**没有可靠沙箱**。因此：

- 第一阶段只支持 `type: data` 的 Mod（纯 `.tres/.tscn`，仍可被恶意资源利用，但风险面小）
- `type: scripted` 需要用户在 Mod 管理器里明确勾选“允许脚本”，并在启动时二次确认
- 不做自动下载/自动更新；Mod 由用户手动放入 `user://mods/`
- 可选：manifest 带 sha256，加载器校验并显示“未签名/已修改”
- 文档明确：不要安装来源不明的 Mod

---

## 8. Mod 管理器（规划 UI）

基地主菜单加“Mod”入口：

- 列表：名称/版本/类型/状态（启用/错误/缺失依赖）
- 启用/禁用、调整加载顺序、查看错误详情
- “打开 Mod 文件夹”
- 修改后提示重启（内容注册在启动时完成）
- 存档里有缺失 Mod 物品时，高亮提示

---

## 9. API 版本与兼容

- `content_api`：数据结构版本；加字段兼容，删/改语义升版本
- 发布流程：先升 `content_api`，再给迁移/兼容层，最后更新示例 Mod
- 官方内容也走同一 Registry（吃自己的狗粮），保证 Mod 与官方路径一致
- 提供 `tools/validate_mod.gd`（规划）：加载前静态检查 id、引用、装备槽、掉落表、地图场景

---

## 10. 分阶段落地计划

| 阶段 | 内容 | 验收 |
|---|---|---|
| P10-A | ContentRegistry 包裹 ItemDatabase，裸 id -> `core:` 别名，旧档兼容 | ✅ 完成：核心物品注册/完整 id 存档/旧档可读 |
| P10-B | MapData/EnemyData 走 Registry；基地地图列表从 Registry 取；NPC/掉落/装备布局也注册 | ✅ 完成：地图/敌人/NPC/掉落/装备布局注册，MapData.enemy_roster_ids |
| P11-A | ModLoader 扫描 `user://mods/*/mod.json`，加载数据型 Mod（散文件） | 放入示例 Mod，物品/武器出现在基地 |
| P11-B | `.pck` 挂载 + 依赖/顺序/冲突 + 校验报告 | 两个 Mod 有依赖时按顺序加载 |
| P12-A | Mod 管理器 UI + 缺失内容占位 + 原子存档/备份 | 删除 Mod 后旧档不崩，显示占位 |
| P12-B | 脚本型 Mod（自定义敌人行为/新武器逻辑） | 示例脚本 Mod 可运行，风险提示 |

每阶段结束都要：
- 官方内容走同一路径
- 存档兼容测试
- 至少一个示例 Mod 放入 `docs/examples/mod_sample/`

---

## 11. 现阶段（v1.9）的临时约定

在 ModLoader 落地前，请按下面方式加内容，未来迁移成本最低：

1. 所有新内容放标准目录：`data/items`、`data/weapons`、`data/enemies`、`data/maps`、`data/loot`、`data/equipment`
2. id 用 `小写字母+下划线`，不要带冒号；不要和已有 id 重复
3. 不要修改已有 id（会被旧档引用）
4. 武器/敌人/地图都通过 `.tres` 引用，不要硬编码路径到脚本
5. 敌人行为先用现有状态机；需要新行为时先提需求，等 P12-B 的 `behavior_id` 扩展点
6. Mod 相关代码（`ModLoader`、`ContentRegistry`）**现在不要写**，避免和 P10 重构冲突

---

## 12. 相关文档

- `docs/开发参考/物品与武器TRES.md`：当前加内容流程
- `docs/开发参考/地图制作指南.md`：地图制作
- `# FPS 开发文档.md`：整体架构与路线
