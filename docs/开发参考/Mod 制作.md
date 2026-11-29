# Mod 制作（数据 Mod · P1）

> 2026-11-29。当前是**数据 Mod**：只加 `.tres` 内容和资源，不加载 Mod 脚本、不支持 zip/PCK、不做依赖排序。P1 已实现 `ModLoader` + 命名空间注册。

## 1. 能做什么

- 新增物品/武器/配件/身体改造（`data/items`、`data/weapons`、`data/attachments`、`data/body_modifications`）。
- 新增敌人/地图/NPC/掉落表/装备布局/技能（同名 `data/` 子目录）。
- 物品会被现有系统识别：商店、掉落、图鉴、改装、CBM 安装、存档（完整 id）。
- 提供包图标（`mod.json` 的 `icon`），`user://` 下的 PNG 会被运行时转成 `ImageTexture`。

## 2. 安装位置

| 位置 | 用途 |
|---|---|
| `res://mods/<pack>/` | 随项目/导出包分发（开发时直接放这里） |
| `user://mods/<pack>/` | 玩家外部安装：`%APPDATA%\Godot\app_userdata\Project- Zero-G\mods\` |

启动时 `ModLoader`（ContentRegistry 之前的 Autoload）先扫描两个根目录，`ContentRegistry` 再按命名空间注册。

## 3. 目录结构

```text
mods/wasteland_pack/
├── mod.json                  # 必需
├── README.md
├── assets/
│   └── pistol.png            # 图标（CC0）
└── data/
    ├── items/
    ├── weapons/
    │   └── wasteland_pistol.tres
    ├── attachments/
    └── body_modifications/
        └── 其它可选：enemies/ maps/ npcs/ loot/ equipment/ skills/
```

## 4. mod.json

```json
{
  "id": "wasteland_pack",
  "name": "废土补给包",
  "version": "1.0.0",
  "author": "社区示例",
  "description": "示例数据 Mod",
  "icon": "assets/pistol.png",
  "enabled": true
}
```

| 字段 | 说明 |
|---|---|
| `id` | 命名空间，必须唯一；物品完整 id = `id:物品短id` |
| `icon` | 可选，包图标；相对包根目录。物品没写 `icon` 时自动用它 |
| `enabled` | 可选，`false` 跳过该包 |

## 5. 内容规则

- `.tres` 里的 `id` 写**短 id**（如 `wasteland_pistol`）；注册后完整 id 为 `wasteland_pack:wasteland_pistol`。
- 短 id 在全局唯一时可直接用短 id（`get_item("wasteland_pistol")`）；与 core 冲突后短 id 变歧义返回 null，必须用完整 id。
- 资源引用：
  - 共用游戏资源：直接写 `res://...`（音效、SpriteFrames、弹道视觉）。
  - Mod 自带资源：`res://mods/<pack>/assets/...`（需被 Godot 导入，推荐）。
  - `user://` 包的 PNG 不会自动导入——用 `mod.json` 的 `icon` 做包图标，或改用 `res://` 资源。
- 武器/配件/改造的字段与 core 相同，见 [武器系统](武器系统.md)、[生命与改造](生命与改造.md)。

## 6. 存档与缺 Mod

- 新存档只写完整 id（`wasteland_pack:wasteland_pistol`）。
- 缺 Mod 时 `ContentRegistry` 查不到物品，`SaveSystem` 会警告并跳过该堆，不崩溃；重新装回 Mod 后原 id 可恢复。

## 7. 示例包

`mods/wasteland_pack/`：

- 一把 9x19「废土手枪」（弹容 8、耐久 600、`series = wasteland`）。
- 图标来自 OpenGameArt **CC0 Firearm Icons**（作者 AntumDeluge，原始来源 turacept，CC0）。
- 外部安装验证：复制到 `%APPDATA%\Godot\app_userdata\Project- Zero-G\mods\wasteland_ext\`，改 `id` 为 `wasteland_ext`，启动后日志出现 `已加载 2 个 Mod：wasteland_pack(res), wasteland_ext(user)`，物品数 +1。

## 8. 游戏内 Mod 管理

主菜单「Mod 管理」按钮（`ModPanel`）：

- 列出 `res://mods` + `user://mods` 发现的所有包，显示名称、id、版本、来源（项目内/外部）。
- **启用/禁用**、**↑/↓ 调整加载顺序**（顺序决定命名空间冲突时谁先注册）。
- 「打开 Mods 文件夹」直接打开 `user://mods`；「重新扫描」刷新列表。
- 配置保存在 `user://mods_config.json`：`{"order": ["id"...], "disabled": ["id"...]}`。
- **启用/禁用/排序在下次启动时生效**：`ContentRegistry` 只在启动时扫描，运行中不会卸载已注册内容。
## 8. 限制 / 下一步

| 限制 | 说明 |
|---|---|
| 不支持 Mod 脚本 | 只加载资源，不执行 `.gd` |
| 不支持 zip/PCK | 只扫描文件夹 |
| 无依赖/加载顺序 | 包之间不能互相引用 |
| `user://` 贴图需包图标回退 | 独立 PNG 不会自动 import |
| 内容类型覆盖 | 物品/武器/配件/改造/敌人/地图/NPC/掉落/装备/技能已接；其它类型需要扩展 `_scan_mods()` |

下一步（P2）：包内 `scripts/` 可选钩子、`.pck`/zip 安装、依赖排序、Mod 列表 UI（启用/禁用/排序）。
