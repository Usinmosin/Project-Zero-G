# TrenchBroom 中文速查 / 第一间房

> 适用：TrenchBroom 2026.2 + FuncGodot 2025.12 + `Project: Zero-G`
> 现状：TrenchBroom **没有内置中文界面**，下面把常用界面翻成中文，并按“只学 6 个操作”的顺序走一遍。

---

## 1. 先记住：TrenchBroom 只做几何

本项目的 FGD 目前只有几何实体：

| classname | 作用 |
|---|---|
| `worldspawn` | 地图默认实体，里面的画刷是静态世界几何 |
| `func_geo` | 可碰撞几何（推荐做墙/地板/天花板） |
| `func_detail` | 可碰撞，但不参与遮挡剔除（细节装饰） |
| `func_detail_illusionary` | 无碰撞装饰 |
| `func_illusionary` | 无碰撞 + 遮挡剔除 |

**玩家出生点、敌人刷新点、撤离点、战利品容器不在 TrenchBroom 里放**，它们在地图场景（Godot）里加。
所以 TrenchBroom 里你只需要：**画房间 → 贴纹理 → 存 `.map`**。

---

## 2. 界面翻译

### 顶部菜单

| 英文 | 中文 | 用途 |
|---|---|---|
| File | 文件 | 新建/打开/保存/另存 |
| Edit | 编辑 | 撤销/复制/粘贴/删除 |
| View | 视图 | 2D/3D 布局、网格、显示选项 |
| Map | 地图 | 地图属性、检查、编译 |
| Entity | 实体 | 创建/删除实体、实体浏览器 |
| Tools | 工具 | 画刷/裁剪/旋转/缩放/UV |
| Help | 帮助 | 快捷键/文档 |

### 常用面板

| 英文 | 中文 | 说明 |
|---|---|---|
| Inspector | 检查器 | 选中对象后在这里改属性 |
| Face | 面 | 纹理、UV、表面属性 |
| Entity | 实体 | classname、origin、angle 等 |
| Texture Browser | 纹理浏览器 | 选贴图 |
| Entity Browser | 实体浏览器 | 选 classname |
| Console | 控制台 | 报错、编译信息 |
| Grid | 网格 | 建议 32（项目 1 单位≈3.2cm，32≈1m） |
| Snap to Grid | 吸附网格 | 保持开着 |
| Create Brush | 创建画刷 | 最常用工具 |
| Select | 选择 | 选画刷/实体 |
| Clip | 裁剪 | 切斜角/开口 |
| Vertex | 顶点 | 微调形状 |
| Rotate / Scale / Shear | 旋转/缩放/斜切 | 变换 |
| UV Editor | UV 编辑器 | 调纹理平铺 |

### 检查器里最常见的字段

| 字段 | 含义 |
|---|---|
| `classname` | 实体类型（本项目选 `func_geo`） |
| `targetname` | 目标名（触发/门用，当前项目少用） |
| `origin` | 实体原点 |
| `angle` | 朝向（度） |
| `spawnflags` | 生成标志（按 FGD 定义） |
| `texture` | 面的贴图名 |
| `surface` / `content` / `flags` | 表面/内容/标志（保持默认即可） |

---

## 3. 只学 6 个操作

1. **新建地图**：`File → New Map`，游戏选 `Project: Zero-G`。
2. **画一个盒子**：选 `Create Brush`，在 2D 俯视图拖一个矩形，再在 3D/侧视把高度拖出来。
3. **改实体类型**：选中画刷 → `Entity` 面板 → `classname` 填 `func_geo`。
4. **贴纹理**：打开 `Texture Browser`，选 `dev_grid`，选中面后在 `Face` 面板应用。
5. **存地图**：`File → Save`，存到项目的 `maps/`，例如 `maps/my_first.map`。
6. **在 Godot 里 Build**：地图场景里选中 `FuncGodotMap`，`Local Map File` 指向这个 `.map`，点检查器里的 **Build Map**。

> 不要一上来学旋转、斜切、UV 对齐。先把“方块房间”跑通，再学裁剪做门洞。

---

## 4. 第一间房：30 分钟流程

### 4.1 TrenchBroom 里

1. 网格设 **32**，打开吸附。
2. 用 `Create Brush` 画地板：约 `512 × 512 × 32`（16m × 16m × 1m）。
3. 复制地板做天花板，抬高到 `y=256`（约 8m）。
4. 画 4 面墙，厚度 32，围住 16m × 16m。
5. 全部选中 → `classname` 设为 `func_geo`。
6. 贴 `dev_grid`（或你导入的金属贴图）。
7. 用 `Clip` 在其中一面墙切一个 2m 宽的门洞。
8. 保存 `maps/my_first.map`。

### 4.2 Godot 里

1. 复制 `scenes/maps/templates/map_template.tscn` → `scenes/maps/my_first.tscn`。
2. 在 `Map` 节点下加一个 `FuncGodotMap`。
3. `Local Map File` 选 `res://maps/my_first.map`。
4. 点 **Build Map**，确认 `Map` 下出现几何。
5. 移动 `Player` 到房间里，`Spawn01..04` 摆到地面，`ExtractionZone` 放到角落。
6. 保存场景。
7. 在 `data/maps/` 新建 `MapData`，`scene` 指向 `my_first.tscn`，填 `min_level` 和敌人池。
8. 基地 → 选图 → 出击测试。

### 4.3 必须检查

- 玩家会掉下去 → 地板没有碰撞或 `classname` 不是 `func_geo`。
- 地图是黑的 → `WorldEnvironment`/灯光没保留。
- 看不到纹理 → 贴图不在 `textures/`，或 TrenchBroom 里显示 `__TB_empty`。
- 敌人不动 → 没烘 `NavigationRegion3D` 或刷怪点不在导航范围内。

---

## 5. 纹理和材质

- TrenchBroom 的贴图根目录：项目的 `textures/`。
- 现在可用的开发贴图：`textures/dev_grid.png`。
- 正式贴图建议按 `textures/<区域>/<材质>.png` 放，TrenchBroom 里会显示相对路径。
- FuncGodot 会按贴图名自动生成材质；不要手动在 Godot 里给每个面挂材质。
- 贴图**必须是 2 的幂尺寸**（256/512/1024），否则 UV/平铺会出问题。

---

## 6. 常见报错

| 现象 | 原因 | 处理 |
|---|---|---|
| 游戏列表没有 `Project: Zero-G` | TrenchBroom 配置目录不对 | 确认 `D:\TrenchBroom\games\ProjectZeroG\GameConfig.cfg` 存在，重启 TB |
| 地图里显示 `__TB_empty` | 贴图名不在 `textures/` | 换 `dev_grid` 或导入贴图 |
| Build Map 报 map 文件不存在 | `Local Map File` 路径错 | 用 `res://maps/xxx.map` |
| 几何在 Godot 里不可见 | 没点 Build / 没保存 `.map` | 先存 TB，再 Build |
| 玩家穿过地板 | 画刷没设 `func_geo` 或碰撞层不是 4 | 选中画刷改 classname，检查 `worldspawn`/`func_geo` 覆盖 |
| 地图太大/太小 | 单位比例 | 项目 1 unit ≈ 3.2cm；门高约 64–72，房间 512 左右 |

---

## 7. 建议的学习顺序

1. 方块房间 + 门洞（本节）
2. 复制/旋转模块做走廊
3. Clip 做斜坡/斜墙
4. 用 `func_detail` 加管道/箱子
5. 学 UV 平铺和贴图对齐
6. 最后再学实体/触发（当前项目还用不到）

先做一张 16m × 16m 的可玩房间，比看完整教程更有用。
