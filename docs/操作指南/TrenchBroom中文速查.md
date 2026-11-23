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

## 3.5 开门洞 / 窗洞（两种做法）

### 做法 A：CSG Subtract（推荐，最快）

TrenchBroom 自带 CSG 运算：`Edit → CSG → Subtract / Hollow / Merge / Intersect`。

1. 先做出完整房间（可以画一个大方块，`Edit → CSG → Hollow`，墙厚 = 当前网格）。
2. 在门口位置画一个**门形画刷**：宽约 128、高约 128–144、厚度比墙厚多 16（保证穿透墙体）。
3. **只让要开洞的墙可见**：选中门形画刷后，把其他不想被切的画刷先 `View → Hide`（CSG Subtract 会作用于所有可见、可选的画刷）。
4. 选中门形画刷 → `Edit → CSG → Subtract`。
5. 删掉残留的门形画刷（如果有），检查门洞四周有没有薄片/漏光。
6. 用 `func_detail` 画门框/门槛，避免门洞边缘太薄。

窗洞同理：画一个窗形画刷，Subtract。

### 做法 B：Clip 切成 4 块（更可控）

1. 选中墙，`Edit → Tools → Clip Tool`。
2. 在 2D 视图点两个点定义切线（可再加第三个点定义斜面）。
3. 用 `Toggle clip side` 切换“保留哪边/切成两块”，按 `Perform clip` 应用。
4. 重复切出左、右、上、下四块，删掉中间那块，就是门洞。
5. 优点：不会生成一堆碎片画刷；缺点：切斜角/异形门洞比较费操作。

### 门洞尺寸建议

- 门：宽 64–80、高 96–112（约 2–2.5m 宽、3–3.5m 高）。
- 走廊：宽 128–192，高 112–128。
- 窗：宽 64–96、高 64，窗台高 96。

> 门洞边缘至少留 16–32 厚度，否则碰撞和光照会漏。

---

## 3.6 更复杂的形状

按“从简单到难”用这四样：

| 工具/操作 | 用途 | 入口 |
|---|---|---|
| **Clip Tool** | 斜墙、斜坡、斜切门洞 | `Edit → Tools → Clip Tool` |
| **Vertex Tool** | 拖顶点做非轴对齐形状（棱台、斜面） | `Edit → Tools → Vertex Tool` |
| **CSG Merge** | 把多个凸画刷合并成一个凸体 | `Edit → CSG → Convex Merge` |
| **CSG Subtract** | 从墙里挖洞、挖凹槽、做拱门 | `Edit → CSG → Subtract` |
| **Sweep** | 沿路径扫掠面，做管道、拱、楼梯扶手 | 选中面后 `Edit → Tools → Sweep` |
| **Rotate / Shear** | 旋转/斜切整体 | 工具栏 Rotate / Shear |

### Clip 的关键点

- 2 个点先定一个平面，TrenchBroom 会自动猜第三个方向；不满意就点第三个点。
- 在 3D 视图里双击一个面，可以直接“匹配这个面”的裁剪平面，做贴合其他几何的斜切很好用。
- 三种模式：保留前、保留后、切成两块；用 `Toggle clip side` 循环。
- 裁剪点会吸附网格；先把网格调到 8/16 再切细节。

### 复杂形状的原则

1. **画刷必须是凸的**；凹形用多个凸画刷拼，或用 CSG Subtract 自动切。
2. 先用大块方块定比例，再用 Clip/Vertex 做斜面。
3. 管道、拱、曲线用 Sweep；不要用几十个方块硬拼。
4. 细节（栏杆、管道、装饰）用 `func_detail`，不要参与大范围遮挡。
5. 每次 CSG 后检查有没有零厚度/重叠面，避免漏光和碰撞异常。

---

## 3.7 按“面”贴材质（不整块刷）

你之前“只能给整个物体选材质”，是因为选中的是**画刷（Brush）**，不是**面（Face）**。
TrenchBroom 的规则很简单：

- 选中**画刷**时点材质 → 整个画刷的所有面都换
- 选中**面**时点材质 → 只换选中的面

### 先切到 Face 检查器

`View → Switch to Face Inspector`（或检查器顶部的 **Face** 标签）。
只有在这个面板里，才能看到/修改单面的 offset、scale、angle、UV。

### 选面

| 操作 | 效果 |
|---|---|
| `Shift + 左键` 点一个面 | 选中一个面 |
| `Ctrl + Shift + 左键` | 加选/减选面 |
| `Shift + 双击` 画刷 | 选中这个画刷的**所有面** |
| `Ctrl + Shift + 双击` | 把该画刷所有面**追加**到当前选择 |
| `Shift + Alt + 双击` 一个面 | **泛洪选择**：把相连的共面墙/地板整片选中（跨多个画刷也行） |
| `Ctrl + Shift + 左键拖动` | 刷选多个面 |

> 最常用的是 **Shift+双击**（整块画刷的所有面）和 **Shift+Alt+双击**（一整面墙/地板）。

### 贴材质

1. 选好面（3D 视图里选，面会有高亮边框）。
2. 打开材质/纹理浏览器（Material/Texture Browser）。
3. **左键单击**一个材质 → 只应用到当前选中的面。
4. 如果只选了画刷没选面 → 应用到整个画刷。

### 单面调整（Face 检查器）

| 控件 | 作用 |
|---|---|
| X/Y Offset | 纹理在面上的平移 |
| X/Y Scale | 纹理平铺次数/拉伸 |
| Rotation | 纹理旋转角度 |
| Surface Flags / Value | 表面属性（按 FGD/引擎） |

- **UV Editor** 只在**选中一个面**时可用；多选面时只能改数值。
- 面板下方有 **Align / Justify / Fit** 按钮：
  - Align：让纹理平行于某条边，重复点切换边
  - Justify：把纹理对齐到面的包围盒
  - Fit：把纹理缩放到正好铺满（按住 Ctrl 可以循环 1/n 的细分，适合 trim sheet）

### 把材质和 UV 从一面复制到另一面

1. `Shift + 左键` 选中**源面**。
2. 按住 `Alt`：
   - 左键单击目标面：复制到该面
   - 左键拖动：复制到拖过的所有面
   - 左键双击目标画刷：复制到该画刷所有面
3. 变体：
   - `Alt + Shift`：旋转 UV 轴到目标面（仅 Valve 220 格式）
   - `Alt + Ctrl`：**只复制材质**，保留目标的 offset/scale

也可以 `Ctrl+C` 复制源面，选目标面后 `Ctrl+V` 粘贴（材质+属性一起）。

### 批量替换

`Edit → Replace Material…`：左边选旧材质，右边选新材质，点 Replace。
- 没有选中面时替换全图
- 选中面时只替换选中的面

### 贴图不拉伸的技巧

- 平面墙/地板用 **Valve 220** 格式（项目就是），TrenchBroom 会用 **Parallel** 投影，斜面上比 Quake 的 paraxial 投影更不容易拉伸。
- 长墙用 `Fit` 或手动把 X Scale 设成 `墙长 / 贴图宽`，让平铺次数是整数。
- 斜墙先 `Align`，再微调 Offset，不要硬拉 Scale。
- 打开 **Alignment Lock**（Preferences 里）后，移动/旋转画刷时纹理不会跟着漂移；这个功能在 Valve 220 下效果最好。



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

### 4.4 更新 `.map` 后怎么同步到 Godot

TrenchBroom 保存 `.map` 只是改了源文件，Godot 里已经 Build 出来的几何**不会自动更新**。

1. TrenchBroom：`File → Save`（Ctrl+S），确认存到项目的
   `D:\doomlike\Project Zero-G\maps\1.map`。
   - 如果存在别处：`File → Save As` 到项目 `maps/`，或手动复制：
     ```powershell
     Copy-Item "D:\TrenchBroom\maps\1.map" "D:\doomlike\Project Zero-G\maps\1.map" -Force
     ```
2. Godot：打开 `scenes/maps/first_map.tscn`。
3. 选中 `Map/FuncGodotMap`。
4. 如果场景里已经保存过 Build 出来的子节点：先点 **Clear Map**，再点 **Build Map**。
   - 不先 Clear 可能会出现旧几何 + 新几何叠在一起。
5. `Ctrl+S` 保存场景。
6. F6 运行，确认：
   - 地板/墙是新的；
   - 玩家没有掉出地图；
   - 门、刷怪点、物资点还在合理位置（地图布局变了就要手动挪）。
7. 布局变化较大时，重新选中 `NavigationRegion3D` → **Bake NavigationMesh**。

> `first_map.tscn` 已经把当前 `.map` 的几何烘焙进场景（`Map/FuncGodotMap/entity_0_worldspawn`），
> 所以打开场景就能看到地图，不用先点 Build。
> 你更新 `.map` 之后仍然要按上面的 Clear Map → Build Map 重新烘焙；根节点的 `first_map_bootstrap.gd`
> 只是“场景里没有几何时”的运行时兜底。

### 4.5 在 Godot 里还是看不到地图？

按顺序检查：

1. **打开的是不是 `scenes/maps/first_map.tscn`**，不是 `main.tscn` 或其它场景。
2. 展开 `Map → FuncGodotMap`，看有没有 `entity_0_worldspawn` 子节点：
   - 有：几何已经在场景里，选中它按 **F**（Frame Selected）把视角拉过去。
   - 没有：说明场景还没 Build 过，选中 `FuncGodotMap` 点 **Build Map**。
3. 几何可能被贴图/材质盖成黑块：
   - 选中 `entity_0_worldspawn` → 看 `MeshInstance3D` 是否可见；
   - 在视口右上角切换 **Display Wireframe**，能立刻看到轮廓。
4. 地图在很远的地方：选中 `entity_0_worldspawn` 按 **F**；或选中 `Player` 按 F 看出生点。
5. 更新后仍显示旧图：**Clear Map → Build Map**，再 `Ctrl+S`；必要时关闭场景重开。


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
