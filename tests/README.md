# tests

> 自动化测试脚本目前放在仓库外的固定目录，**不随仓库分发**；这里只记录依赖和用法，避免换机器后找不到。

外部目录：

```text
C:\Users\Pagliacci\Documents\deepseek-harness\default-workspace\_tools
C:\Users\Pagliacci\Documents\deepseek-harness\default-workspace\_testbed
```

需要的环境：

- Godot：`F:\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe`
- PowerShell 执行策略：`Set-ExecutionPolicy -Scope Process Bypass`
- 测试副本 `_testbed` 由脚本自动同步；`project.godot` 会改名成 `doomlike_devtest`，不碰正式存档

## 跑法

```powershell
cd "C:\Users\Pagliacci\Documents\deepseek-harness\default-workspace"

# 全量（headless）
.\_tools\run_all_suites.ps1

# 单个套件；名称见 _tools/run_all_suites.ps1 里的 $suites
.\_tools\run_all_suites.ps1 -Only music

# UI 截图对比（窗口模式，不能用 headless）
.\_tools\run_ui_snapshots.ps1
.\_tools\run_ui_snapshots.ps1 -Update
```

日志：`_tools\_suite_logs\<runner>.log`；UI 快照基线：`%APPDATA%\Godot\app_userdata\doomlike_devtest\ui_snapshots\`。

## 为什么不在本仓库

- 测试脚本会注入 `SuiteRunner` autoload、改写 `project.godot`，不适合进导出包
- Godot 的 `all_resources` 导出会把仓库内 `.gd` 一起打包，测试 runner 进仓库需要额外 `exclude_filter`

如果以后要 CI / 换机器复现，优先把 `_tools/*.gd` 和 `run_all_suites.ps1` 迁进 `tests/`，并在 `export_presets.cfg` 排除 `tests/*`。
