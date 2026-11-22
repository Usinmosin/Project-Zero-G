# Blender 渲染武器精灵：参数怎么调

> 你已经会建模和摆姿势，这里只解决“怎么渲成游戏里想要的效果”。
> 目标格式：**320×180 RGBA PNG**，和现有 `sprites/weapons/pistol_1911/` 一致。

---

## 1. 先定三个锚点

在 Blender 里先把这三件事固定下来，后面所有帧都不要动：

1. **相机不动**：正交相机，位置/旋转拍完后锁定（`Object → Lock → All Transforms`）。
2. **武器原点不动**：把枪的握把/枪身根节点放在 `(0,0,0)`，所有帧只动枪，不动相机。
3. **画面裁切不动**：固定分辨率，不要每帧自动裁剪；后坐力用空物体位移，不要推相机。

> 关键：**每一帧的构图必须完全一致**，否则动画会抖。后坐力是“枪在画面里动”，不是相机跟着动。

---

## 2. Blender 场景设置

### 2.1 相机

| 设置 | 值 |
|---|---|
| Type | **Orthographic**（正交，避免透视让枪身变形） |
| Position | 例如 `(0, -4, 0.9)`，朝 +Y 看 |
| Rotation | `(90°, 0, 0)`（相机看 +Y） |
| Ortho Scale | 先设 `2.0`，再按构图微调；它决定画面里能装下多宽的世界 |

正交相机的 `Ortho Scale` ≈ 画面横向覆盖的世界单位；16:9 时纵向 = 横向 × 9/16。把枪长（比如 1.2m）放进 60–70% 画面宽度即可。

### 2.2 输出

| 设置 | 值 |
|---|---|
| Resolution | **640×360** 渲染，最后缩到 **320×180**（留 2 倍余量，边缘更干净） |
| Resolution % | 100 |
| Frame Rate | 12 或 24（按你的动作节奏） |
| Film → Transparent | **开**（透明背景） |
| Output → File Format | **PNG** |
| Color → RGBA | **RGBA** |
| Color Depth | 8-bit |

### 2.3 色彩管理（最容易出错的地方）

| 设置 | 值 | 原因 |
|---|---|---|
| View Transform | **Standard** | Filmic/AgX 会让颜色变灰、对比变低，和手绘 sprite 不搭 |
| Look | None | 不要电影感 |
| Exposure | 0 | 不要自动曝光 |
| Gamma | 1.0 | 保持原色 |
| Sequencer | 关 | 避免二次色彩处理 |

### 2.4 灯光

- 用 **3 点光**：主光（Area，左上）、补光（Area，右下，弱）、轮廓光（Area，后方）。
- 灯光**不要**跟随相机；固定在世界里，保证每帧明暗一致。
- 不想调灯光：给材质加 Emission 或使用 `Workbench` 渲染引擎的 Flat/Studio，适合先出灰模。
- 透明背景下不要开阴影落地（`Film → Transparent` 时阴影会变成黑边）。

### 2.5 采样 / 抗锯齿

- EEVEE：TAA Samples 16–32；边缘太糊就降到 8；像素风可以在缩小后用最近邻。
- Cycles：Samples 64–128，Denoise 开；透明背景记得 `Film → Transparent`。
- 不要开 Motion Blur（动画帧会糊）。

---

## 3. 动画怎么摆

### 武器 idle / fire / reload

- 建一个空物体 `WeaponRig`，枪的模型父级到它；所有位移/旋转都动 `WeaponRig`。
- 枪口、握把、弹匣位置在每帧保持同一局部坐标，只做后坐/换弹动作。
- `idle`：1–2 帧，轻微上下 1–2cm。
- `fire`：3–5 帧。第 1 帧后坐最大（枪身后退 2–4cm、上抬 2–5°），第 2–3 帧回位；枪口焰可以单独一层，也可以画在帧里。
- `reload`：4–8 帧，弹匣/拉栓动作按关键姿势摆，不要每帧都重新建模。

### 瞄准 `aim`

- 单独摆一个抬枪/贴腮姿势，渲染 1 帧作为 `aim`。
- 游戏里右键还会缩 FOV（`WeaponData.aim_fov`），所以 aim 帧只需要“姿势”，不需要把画面放大。

### 换弹变体

项目支持：
`reload` / `reload_empty` / `reload_tactical` / `reload_stage_1` / `reload_stage_2`。
没有对应帧时游戏会自动回退到 `reload`，所以第一版只做 `idle / fire / reload / aim` 也能跑。

---

## 4. 导出与命名

Blender 输出：

```text
render/weapon_rifle/0001.png
render/weapon_rifle/0002.png
...
```

先批量缩到 320×180（保持透明）：

```powershell
# ImageMagick 示例；没有就 Aseprite/Photoshop 批量
magick mogrify -path sprites/weapons/my_rifle -resize 320x180 render/weapon_rifle/*.png
```

再按动画改名：

```text
sprites/weapons/my_rifle/
  idle_01.png
  fire_01.png fire_02.png fire_03.png fire_04.png
  reload_01.png ... reload_06.png
  aim_01.png
```

然后：

```powershell
python tools\build_sprite_frames.py `
  --input sprites/weapons/my_rifle `
  --output data/weapons/frames/my_rifle_frames.tres `
  --fps idle=6,fire=12,reload=8,aim=1
```

把 `.tres` 拖进 `WeaponData.sprite_frames`。

---

## 5. Godot 里的位置/大小怎么调

当前 HUD 的武器精灵默认 `scale = 2.475`（`scenes/ui/hud.tscn`）。

### `screen_scale`：整体大小

- `0` = 用默认 2.475。
- 大于 0 = **乘在默认值上**：`实际缩放 = 2.475 × screen_scale`。
- 你渲染 320×180 时，保持 `0` 即可。
- 如果你渲染 640×360 直接进游戏，想保持同样屏幕大小，设 `screen_scale = 0.5`。
- 公式：`屏幕宽度 = 贴图宽度 × 2.475 × screen_scale`。

### `screen_offset`：整体位置

- 单位是**屏幕像素**，正 y 向下。
- 它移动整个 `WeaponView`（枪 + 配件层），适合把枪放到屏幕右下角、避开准星。
- 例：`Vector2(20, 40)` = 向右 20px、向下 40px。

### `sprite_offset`：贴图内部偏移

- 单位是**贴图像素**，只移动 `AnimatedSprite2D` 和它的配件层，不移动视图根。
- 适合贴图四周透明边距很大、或想让枪口对准某个点。
- 它会被 `2.475 × screen_scale` 放大，所以 1px 贴图偏移 ≈ 2.475 屏幕像素。

### 推荐校准顺序

1. 渲染一张 320×180 的 `idle`，枪口大概在画面右侧 70% 位置。
2. 游戏里把 `screen_scale` 保持 `0`。
3. 用 `screen_offset` 把枪整体放到你满意的位置（先不管细节）。
4. 如果枪口/准星对不上，再用 `sprite_offset` 微调贴图内部位置。
5. 最后调 `fire` 的后坐幅度，让枪在屏幕上“顶一下”但不飞出画面。

---

## 6. 常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| 颜色发灰 | View Transform 用了 AgX/Filmic | 改 **Standard**，Look=None |
| 边缘有白边/黑边 | 透明背景 + 预乘 Alpha | 输出 RGBA，缩小后用 Aseprite 检查边缘；必要时 1px 内缩 |
| 每帧大小/位置抖 | 相机或裁切在动 | 锁相机，只动 `WeaponRig` |
| 枪口位置每帧变 | 模型原点/父级不一致 | 所有帧共用同一个 `WeaponRig` 原点 |
| 游戏里枪太大/太小 | 贴图分辨率变了 | 按 `屏幕宽度 = 贴图宽 × 2.475 × screen_scale` 反推 |
| 换弹动画不播 | SpriteFrames 里没有对应动画名 | 用 `reload` 兜底，或按命名加 `reload_empty` 等 |
