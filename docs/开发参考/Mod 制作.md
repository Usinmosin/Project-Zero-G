# Mod 制作（已移至项目外部）

Mod 示例包、制作资料与**操作手册**都已移到项目外部：

```text
D:\doomlike\Project Zero-G Mods\
├── Mod 操作手册.md     # 玩家安装 + 作者制作 + 脚本 API + 故障排查
└── wasteland_pack\     # 示例包（数据 + mod.gd + CC0 图标）
```

游戏仓库只保留 Mod 支持代码：

- `ModLoader`：扫描 `res://mods` 与 `user://mods`、`mods.json` 配置、脚本钩子
- `ContentRegistry._scan_mods()`：按命名空间注册包内数据
- `ModPanel`：主菜单「Mod 管理」（启用/禁用/排序）
- `ModScript` / `ModContext`：脚本接口

安装路径、`mod.json` 字段、目录结构、字段参考、脚本示例与排查表统一见外部手册。