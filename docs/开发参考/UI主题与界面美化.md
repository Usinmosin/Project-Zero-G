# UI 主题与界面美化

v1.72 实现。统一了全局控件主题、HUD 信息层、菜单动效和标题排版，参考常见 FPS/搜打撤游戏的做法：
深色工业底 + 琥珀强调色、清晰的信息分区、悬停/选中反馈、受击泛红。

---

## 1. 全局主题

`ui/game_theme.tres` + `project.godot`：

```ini
[gui]

theme/custom="res://ui/game_theme.tres"
```

- 由 `UiSkin.build_theme()` **生成**（不是手写），所有场景自动继承；场景里显式 `theme_override_*` 仍然优先
- 主题没定义的图标会回落到 Godot 默认主题，所以不用把每个控件都写全

调色板（`scripts/ui/ui_skin.gd`）：

| 名称 | 值 | 用途 |
|---|---|---|
| `COL_BG` | `#0A0D12` | 最底层背景 |
| `COL_SURFACE` | `#13181F` | 按钮/卡片底 |
| `COL_SURFACE_HI` | `#1C232D` | 悬停 |
| `COL_BORDER` | `#29333F` | 边框 |
| `COL_ACCENT` | `#EDA640` | 强调色（选中/滑条/勾选） |
| `COL_TEXT` | `#D9E3F0` | 正文 |
| `COL_TEXT_DIM` | `#8C99A8` | 次要文字 |

覆盖的控件：

- Button / OptionButton / CheckBox / CheckButton：normal / hover / pressed / disabled / focus
- Panel / PanelContainer / PopupPanel：深色面板 + 阴影
- ProgressBar：深色底 + 强调色填充（HUD 单独覆盖颜色）
- ItemList：深色列表、琥珀选中框、行悬停
- HSlider / VSlider：深色轨道 + 琥珀已填充段
- PopupMenu / LineEdit / 滚动条 / HSeparator / Tooltip

复选框图标是 `sprites/ui/checkbox_*.png`（18×18，程序生成），在深底上清晰可见。

---

## 2. HUD

- **不再有总生命血条**：7 个部位（头/胸/腹/左手/右手/左腿/右腿）各自一条血条
  - 每格：部位名 + `当前 / 上限` + 进度条；两列排列
  - 血量比例 >60% 绿色、30%~60% 黄色、<30% 红色；黑肢显示「黑肢」+ 暗红空条
  - 总生命仍通过 `HealthComponent.current_health` 计算，只是 HUD 不再单独画一条
- 左上角状态区半透明底板：部位血条 / 体力条不再直接飘在 3D 上
- 体力条移到部位血条下方；顶部倒计时加了底板
- 血条/弹药/武器名配色统一；受伤时屏幕边缘泛红（径向渐变 `DamageVignette`，0.6 秒淡出）
- 准星：四段绿色刻度 + 琥珀中心点
- Tab 面板（局内装备/背包）左侧的「健康状态」也用同款部位血条：`UiSkin.build_health_part_row()` 一处生成，HUD 两列 / Tab 单列共用

---

## 3. 菜单与面板

- 主菜单：背景星空缓慢推镜（26 秒往返）、标题白字 + 暖色辉光、标题下分隔线改成琥珀色
- 基地顶栏：标题白字阴影、资金琥珀色、等级冷灰
- 设置 / 商人 / 武器详情的大标题统一用 `UiSkin.style_title()`
- 商人选中的 NPC 按钮、物品列表选中行、改枪槽位都有明确的边框反馈

---

## 4. 改主题的流程

1. 改 `scripts/ui/ui_skin.gd` 里的 `build_theme()` 或调色板常量
2. 重新生成主题资源（必须先 import，否则图标 PNG 还没被识别）：

```powershell
& $godot --headless --path <项目> --import
& $godot --headless --path <项目> --script 'res://tools/make_ui_theme.gd'
```

3. 生成的 `ui/game_theme.tres` 直接覆盖（`tools/make_ui_theme.gd` 只做这一件事）

> 主题 `.tres` 是生成快照：只改 `ui_skin.gd` 而不重新生成，运行时的观感不会变。

想临时试色也可以直接改 `ui/game_theme.tres`，但下次生成会被覆盖。

---

## 5. 测试

`ui_runner` 新增 5 项：

- 项目使用统一 UI 主题（`gui/theme/custom` 指向 `ui/game_theme.tres`）
- 主题资源可加载
- `project.godot` 没有 UTF-8 BOM（否则项目管理器会提示转换）
- HUD 有受击泛红层
- HUD 有状态区 / 倒计时底板
- 总生命血条已移除 + 7 个部位各有自己的血条

`界面` 套件从 28 项变为 35 项；`生命装备` 套件同步改为检查 `hud._health_parts`（7 条部位血条）；`Tab 界面/快捷栏` 套件 33 → 34 项，新增「Tab 面板部位使用同款血条」。
