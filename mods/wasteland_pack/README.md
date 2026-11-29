# 废土补给包（示例数据 Mod）

这是 Project: Zero-G 的最小数据 Mod 示例，用来验证外部 Mod 导入流程。

## 内容

- `wasteland_pistol`：9x19 手枪，弹容 8，耐久 600，`series = wasteland`。

## 目录

```text
mods/wasteland_pack/
├── mod.json          # id / name / version / icon / enabled
├── assets/pistol.png # CC0 图标
└── data/
    └── weapons/wasteland_pistol.tres
```

## 安装

- 开发：直接放在项目的 `mods/` 下，启动即加载。
- 外部：把整个 `wasteland_pack` 文件夹复制到
  `%APPDATA%\Godot\app_userdata\<项目 user 目录>\mods\`，重启游戏。
- 物品完整 id：`wasteland_pack:wasteland_pistol`；短 id 唯一时也可直接用。

## 授权

- 图标：OpenGameArt「CC0 Firearm Icons」by AntumDeluge（CC0），原始来源 turacept。
- 数据：本示例可自由使用。