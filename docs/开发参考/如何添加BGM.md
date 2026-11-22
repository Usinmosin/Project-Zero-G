# 如何添加 BGM

本文档讲背景音乐（BGM）的添加、替换、循环、音量设置和常见问题。整体架构见 `# FPS 开发文档.md`。

---

## 1. 现在的 BGM 是怎么工作的

- **播放器**：`MusicManager`（Autoload，`scripts/services/music_manager.gd`）
- **数据**：`data/music/*.tres`（`MusicTrackData`），启动时自动扫描
- **音频总线**：所有 BGM 走 `Music` 总线（`default_bus_layout.tres` 里已经配好）
- **音量**：设置菜单的“音乐音量”直接改 `Music` 总线的音量，滑条立即生效并保存到 `user://settings.cfg`
- **默认曲目**：

| id | 文件 | 使用场景 |
|---|---|---|
| `menu` | `audio/music/menu_theme.ogg` | 主菜单 |
| `base` | `audio/music/Holst_-_Neptune.ogg` | 基地 |
| `MoonlightIII` | `audio/music/moonlight3loop.ogg` + `_battle.ogg` | 关卡（scene_group=LEVEL） |

> 目前这三首是程序生成的**占位氛围音**，可以直接替换成你自己的音乐。

---

## 2. 添加一首新 BGM

### 第一步：放音频文件

1. 把 `.wav` / `.ogg` / `.mp3` 放进 `audio/music/`
2. 推荐：长音乐用 **OGG**（体积小、可流式），短循环用 **WAV**
3. 等 Godot 导入完成（文件系统面板里出现 `.import`）

### 第二步：开循环

- **WAV**：`MusicManager` 播放时会自动给 `AudioStreamWAV` 设置 `LOOP_FORWARD`，从 0 到结尾循环，不需要手改
- **OGG/MP3**：`MusicManager` 也会设置 `loop=true`；保险起见在导入设置里勾选 **Loop**（Loop Offset 保持 0）

### 第三步：创建 MusicTrackData

1. 在 `data/music/` 右键 → 新建 → 资源 → 选择 `MusicTrackData`
2. 保存为 `data/music/你的曲目.tres`
3. 填：

| 字段 | 示例 | 说明 |
|---|---|---|
| `id` | `station_ambient` | 唯一 id，代码里用它播放 |
| `display_name` | `空间站氛围` | 调试/未来 UI 显示 |
| `scene_group` | `DEFAULT` / `LEVEL` | 默认场景（菜单/基地）或关卡场景 |
| `priority` | `0` | 同组多首时，关卡选 priority 最高的 |
| `stream` | 你的音频 | 把 wav/ogg 拖进来 |
| `volume_db` | `-10` | 相对音量（0 是原始音量，负数是变小） |
| `fade_in` | `2.0` | 淡入秒数 |
| `fade_out` | `1.5` | 切歌时淡出秒数 |
| `loop` | `true` | 是否循环 |
| `bus` | `Music` | 音频总线，保持默认即可 |
| `combat_stream` | 可选 | 同一首曲目的战斗版；留空表示没有战斗音乐 |
| `combat_volume_db` / `combat_fade_in` / `combat_fade_out` | 可选 | 战斗层音量/淡入淡出 |

保存后重启游戏，控制台会打印 `[MusicManager] 已加载 N 首 BGM`。

### 战斗音乐（可选）

- 把战斗版音频也放进 `audio/music/`
- 在 `MusicTrackData.combat_stream` 拖入战斗版
- 进入战斗时 MusicManager 会默认层淡出、战斗层淡入；脱战反向
- 没有 `combat_stream` 的曲目不会触发战斗切换
- 战斗判定由 `CombatDirector` 负责（任意敌人追击/攻击/搜索）

音乐播放器在**主菜单 / 基地 / 局内暂停菜单**的「音乐」按钮；名字显示音频文件名（不带扩展名）。

### 第四步：在场景里播放

在场景脚本的 `_ready()` 里：

```gdscript
MusicManager.play("station_ambient")
```

- 重复调用同一个 id 不会重播（内置判断）
- 切换到另一首会自动交叉淡化
- 停止：`MusicManager.stop(1.5)`（秒）

现有的调用位置：
- `scripts/ui/main_menu.gd` → `MusicManager.play("menu")`
- `scripts/base/base_screen.gd` → `MusicManager.play("base")`
- `scripts/raid/raid_session.gd` → `MusicManager.play("raid")`

---

## 3. 替换现有 BGM

最简单：**保持文件名不变**，直接用新音频覆盖 `audio/music/menu_theme.ogg` 等文件，然后重启游戏。

如果换格式/换文件名：
1. 把新音频拖进 `data/music/menu_theme.tres` 的 `stream` 字段
2. 或者新建 MusicTrackData，把场景里的 `MusicManager.play("menu")` 改成新 id

---

## 4. 音量与设置

- 设置菜单：主音量 / 音效音量 / **音乐音量**（0~100%）
- 音乐音量控制 `Music` 总线；主音量控制 `Master`
- 设置会写入 `user://settings.cfg`，下次启动自动应用
- 暂停游戏时 BGM 继续播放（`MusicManager` 和播放器都是 `PROCESS_MODE_ALWAYS`）

如果要临时静音（例如过场），可以：
```gdscript
MusicManager.stop(0.5)
```
或调 `Settings.set_music_volume(0.0)`（会影响全局设置）。

---

## 5. 常见问题

| 现象 | 排查 |
|---|---|
| 没有声音 | 设置里音乐音量是否为 0；`Music` 总线是否被静音；`MusicManager` 是否在 Autoload 里 |
| 播完就停 | `loop = false`；或 OGG 导入设置没勾 Loop；WAV 路径下 `loop` 要 true |
| 循环处有“咔哒”声 | 音频首尾不匹配；用音频软件做无缝循环，或让首尾都是静音/同相位 |
| 切歌很生硬 | 调大 `fade_in` / `fade_out` |
| 控制台提示没有 BGM | id 拼写错误；`.tres` 不在 `data/music/`；`stream` 为空 |
| 改完没生效 | 重启游戏（曲目在启动时扫描）；编辑器里先保存 `.tres` |
| 主菜单/基地/行动 BGM 不对 | 检查对应脚本里的 `MusicManager.play(...)` id |

---

## 6. 格式与性能建议

- 菜单/基地这种长时间循环：OGG，128~160kbps
- 短循环/音效型 BGM：WAV 16-bit，注意采样率统一 44.1kHz
- 单声道够用；立体声会占双倍内存（WAV）
- 音乐文件和 `.import` 一起提交到版本管理
- 不要把 BGM 放在 `audio/sfx/`（那是音效，走 SFX 总线）

---

## 7. 未来扩展

- 每张地图独立 BGM：给 `MapData` 加 `music_id`，进入 Raid 时 `MusicManager.play(map.music_id)`
- 战斗/安全区分层：**已实现**（`combat_stream` + CombatDirector，见 `docs/开发参考/音乐播放器与战斗音乐.md`）
- 音乐事件（Boss、撤离倒计时）：用 `MusicManager.play`/`stop` + 短音效
- 这些扩展只需要加数据/少量调用，不需要改 MusicManager 的核心逻辑
