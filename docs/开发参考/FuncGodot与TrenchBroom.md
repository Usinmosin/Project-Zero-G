# FuncGodot 与 TrenchBroom

v1.86 配置完成。用 **FuncGodot** 把 TrenchBroom 做的 `.map` 导入 Godot。

---

## 1. 当前配置

| 项 | 值 |
|---|---|
| 插件 | FuncGodot **2025.12**，`addons/func_godot/` |
| 来源 | https://github.com/func-godot/func_godot_plugin/releases/tag/2025.12 |
| 授权 | MIT |
| TrenchBroom | `D:\TrenchBroom`（安装版，游戏配置放 `D:\TrenchBroom\games`） |
| 游戏名 | `Project: Zero-G` |
| TB 游戏配置目录 | `D:\TrenchBroom\games\ProjectZeroG` |
| Map Editor Game Path | `D:\doomlike\Project Zero-G` |
| 地图格式 | Valve / Standard |
| 贴图 | `textures/`，测试贴图 `textures/dev_grid.png` |
| 碰撞层 | World = **4** |

### 项目内资源

| 文件 | 作用 |
|---|---|
| `data/func_godot/project_zero_g_fgd.tres` | 项目主 FGD（worldspawn / func_geo / func_detail…） |
| `data/func_godot/worldspawn.tres` | worldspawn 覆盖：碰撞层 4、凸面碰撞 |
| `data/func_godot/func_geo.tres` | func_geo 覆盖：碰撞层 4、凹面碰撞 + Occluder |
| `data/func_godot/project_zero_g_trenchbroom.tres` | TrenchBroomGameConfig（游戏名/格式/FGD/贴图） |
| `data/func_godot/project_zero_g_map_settings.tres` | FuncGodotMapSettings（缩放 32、贴图/材质目录） |

`project.godot`：

```ini
[func_godot]

default_map_settings="res://data/func_godot/project_zero_g_map_settings.tres"
default_inverse_scale_factor=32.0
```

### 本机 Local Config

FuncGodot 的本机路径存在：

```text
%APPDATA%\Godot\app_userdata\Project- Zero-G\func_godot_config.json
```

内容：

```json
{
  "FGD_OUTPUT_FOLDER": "D:/TrenchBroom/games/ProjectZeroG",
  "TRENCHBROOM_GAME_CONFIG_FOLDER": "D:/TrenchBroom/games/ProjectZeroG",
  "NETRADIANT_CUSTOM_GAMEPACKS_FOLDER": "",
  "MAP_EDITOR_GAME_PATH": "D:/doomlike/Project Zero-G"
}
```

换机器时只需改这个 JSON（或在 `addons/func_godot/func_godot_local_config.tres` 里改完点 Export）。

### 已导出的 TrenchBroom 文件

```text
D:\TrenchBroom\games\ProjectZeroG\
├── GameConfig.cfg
├── project_zero_g.fgd
└── icon.png
```

---

## 2. 在 TrenchBroom 里开始画

1. **重启 TrenchBroom**
2. New Map → 游戏列表里选 **Project: Zero-G**
3. 如果提示 Game Path，选择 `D:\doomlike\Project Zero-G`
4. 贴图列表里应能看到 `dev_grid`
5. 画完保存 `.map` 到项目里（建议 `maps/`）

> 如果没看到游戏：确认 `GameConfig.cfg` 在 `D:\TrenchBroom\games\ProjectZeroG\`，然后完全退出并重启 TrenchBroom。

---

## 3. 在 Godot 里导入地图

1. 把 `.map` 放进项目（例如 `maps/test.map`）
2. 新建场景，加一个 **FuncGodotMap** 节点
3. `Local Map File` 指向 `.map`；`Map Settings` 留空会自动用项目默认的 `project_zero_g_map_settings.tres`
4. 点 Inspector 里的 **Build Map**
5. 把生成好的场景保存成 `.tscn`，在 `MapData.tres` 的 `scene` 里引用

单位：Godot 1 单位 = 1 米；Quake 1 单位 = 1/32 米（`inverse_scale_factor = 32`）。

---

## 4. 当前 FGD 包含的实体

- `worldspawn`：静态世界几何，碰撞层 4
- `func_geo`：可碰撞几何，凹面碰撞 + Occluder，碰撞层 4
- `func_detail`：可碰撞、不遮挡的细节
- `func_detail_illusionary` / `func_illusionary`：无碰撞装饰
- `Phong` / `VertexMergeDistance` / `CullInteriorFaces` 属性

**还没有**玩家出生点、敌人刷怪点、撤离点、容器这些点实体。这些目前继续用 Godot 场景节点；需要做成 FGD 点实体时再加。

---

## 5. 修改后重新导出

改 FGD 或 GameConfig 后：

```powershell
& "F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe" --headless --path "D:\doomlike\Project Zero-G" --script res://tools/export_func_godot_config.gd
```

导出脚本会写 `GameConfig.cfg`、`project_zero_g.fgd`、`icon.png` 到 `D:\TrenchBroom\games\ProjectZeroG`。

验收脚本：

```powershell
& "F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe" --headless --path "D:\doomlike\Project Zero-G" --script res://tools/verify_func_godot_setup.gd
```

---

## 6. 材质浏览器为空？

`GameConfig.cfg` 的 `materials.palette` 指向 `textures/palette.lmp`。TrenchBroom 在加载材质集合前会先读这个调色板，**文件不存在时整组材质都会加载失败**，日志里是：

```text
Could not reload material collections: textures/palette.lmp not found
```

已经补了一个 768 字节的占位 `textures/palette.lmp`。松散 PNG（如 `dev_grid.png`）不依赖调色板颜色，能正常显示；以后用 WAD2 贴图时再换成真正的 Quake 调色板。

另外 TrenchBroom 的 Game Path 存在：

```text
%APPDATA%\TrenchBroom\Preferences.json
```

键：

```text
Games/Project: Zero-G/Path = D:/doomlike/Project Zero-G
```

如果材质还是空：

1. 完全退出 TrenchBroom
2. 确认 `textures/palette.lmp`、`textures/dev_grid.png` 存在
3. 确认上面 Preferences.json 的 `Games/Project: Zero-G/Path` 指向项目根目录
4. 重新打开，**New Map → Project: Zero-G**，不要用旧地图直接打开（旧地图头部可能记录的是 Quake 游戏）

---

## 7. 注意

- 不要改 `addons/func_godot/fgd/func_godot_fgd.tres`（升级会被覆盖）；项目自定义实体放在 `data/func_godot/`
- Local Config 路径只在本机生效，不进版本库
- 贴图放进 `textures/`，文件名就是 TrenchBroom 里的材质名；PBR 后缀（`_normal` 等）会被 TB 隐藏
- Godot 里跑一次 **Import** 让新贴图生成 `.import`，FuncGodot 构建时才能找到材质
