# maps/

TrenchBroom 地图文件（`.map`）放这里，方便 Godot / FuncGodot 按相对路径引用。

推荐流程：

1. TrenchBroom 新建地图 → 保存到 `maps/<名字>.map`
2. Godot 里新建场景，加 `FuncGodotMap` 节点
3. `Local Map File` 选 `res://maps/<名字>.map`
4. Build Map → 保存为 `scenes/maps/<名字>.tscn`
5. 新建 `MapData.tres`，`scene` 指向第 4 步的 `.tscn`，登记到 `data/maps/`
