# 白模生成器（mapgen）

把 JSON 规格生成可编辑的 `.tscn` 白模：墙体自动切门洞、地板按区域上色、夹层/猫道自动带坡道、离线烘焙 `NavigationRegion3D`。

## 文件

| 文件 | 用途 |
|---|---|
| `life_spec.py` / `depot_spec.py` | 设计数据 + 平面预览图；改布局先改这里 |
| `life_1.json` / `depot_1.json` | 生成器输入（由上面脚本生成） |
| `build_map.gd` | 读 JSON，生成 `.tscn` 并烘焙导航 |
| `validate_life.tscn` / `validate_depot.tscn` | 节点数量 + 导航连通性验证 |
| `validate_*_mapdata.tscn` | MapData 刷怪数量/时限验证 |
| `screenshot_life.gd` / `screenshot_depot.gd` | 白模截图 |

## 命令

```powershell
$godot = "F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe"
$proj = "D:\doomlike\Project Zero-G"

# 改布局后先生成平面图 + JSON
& python tools/mapgen/life_spec.py
& python tools/mapgen/depot_spec.py

# 生成生活区（默认参数）
& $godot --headless --path $proj --script res://tools/mapgen/build_map.gd

# 生成仓库区
& $godot --headless --path $proj --script res://tools/mapgen/build_map.gd -- --spec=res://tools/mapgen/depot_1.json --out=res://scenes/maps/depot_1.tscn

# 验证
& $godot --headless --path $proj res://tools/mapgen/validate_life.tscn
& $godot --headless --path $proj res://tools/mapgen/validate_depot.tscn
& $godot --headless --path $proj res://tools/mapgen/validate_life_mapdata.tscn
& $godot --headless --path $proj res://tools/mapgen/validate_depot_mapdata.tscn

# 截图（需要窗口，不要 --headless）
& $godot --path $proj --script res://tools/mapgen/screenshot_life.gd
& $godot --path $proj --script res://tools/mapgen/screenshot_depot.gd
```

## 规格字段

- `rooms`：矩形 + 层高 + 地板色；墙由四边自动生成。
- `openings`：`axis`（`z`=沿 X 的墙，`x`=沿 Z 的墙）、`fixed`、`start/end`、`kind`（`open`/`door`）、`height`。
- `mezzanines`：平台 + `stair`/`stairs`（坡道）；坡道底会向地面下延伸，保证导航连接。
- `props`：白模方块；`mat` 可选 `cover`/`hazard`/`container`/`cold`。
- `loot`：容器；`pool` 可选 `basic`/`medical`/`weapon`/`highvalue`。
- `spawns`/`patrols`/`covers`/`extracts`/`signs`/`lights`/`fixed_enemies`：玩法与表现占位。

## 注意

- 生成阶段会临时摘掉脚本再入树设 owner，出树后恢复；不要在生成器里直接 `add_child` 带 `_ready` 的玩法节点。
- Markers 的 groups 在保存后补回 `.tscn` 文本（PackedScene 在离开树保存时会丢 groups）。
- 改布局后重新生成会覆盖场景里手改的节点；材质阶段请在几何稳定后再开始。
