# AI 导演与战术测试场

v1.41 在敌人战术组件之上增加 AI 导演和专用测试场。

---

## 1. EnemyDirector

`EnemyDirector` 是独立 Node，挂在 `main.tscn`：

```text
EnemyDirector
  min_alive = 2
  max_alive = 6
  wave_size = 2
  reinforcement_interval = 12
```

职责：

- 统计当前存活敌人
- 低于 `min_alive` 且冷却结束 → 从 `enemy_spawn` 点补人
- 不超过 `max_alive`
- 阵容来自 `MapData.enemy_roster_ids` / `enemy_scene`
- 不改敌人状态机，不直接控制单个敌人

信号：

```gdscript
wave_spawned(count)
pressure_changed(alive, maximum)
```

后续扩展波次、压力曲线、Boss、事件时，只扩展这个 Node。

---

## 2. 掩体标记

战术组件支持地图作者摆放的：

```text
enemy_cover 组 Marker3D
```

`EnemyTacticsComponent`：

1. 优先找 `cover_search_radius` 内、且玩家到该点有遮挡的 `enemy_cover`
2. 没有标记时，才用射线在玩家周围采样
3. `point / flank / support` 角色仍然由 `squad_id` 分配

这样掩体质量由关卡作者控制，不依赖纯程序采样。

---

## 3. 测试场

`scenes/main.tscn` 新增 `Map/TacticalArena`：

- 4 组 `StaticBody3D` 掩体
- 每组带一个 `enemy_cover` Marker3D
- 位置在 x≈34~40，避开出生点、物品展示区和常规敌人测试点

同时保留：

- 9 个 `enemy_spawn` 刷怪点
- 灰盒地图敌人池中的 `ranged_scav_rifle_tactical`
- main 全物品展示

---

## 4. 测试

`EnemyDirectorRunner`（7 项）：

- main 挂载 EnemyDirector
- min/max 存活配置
- 测试场有掩护点
- 测试场保留刷怪点
- 战术敌人数据已注册
- 清场后没有敌人
- 导演会补充敌人

`EnemyTacticsRunner`（4 项）：

- 战术数据
- Tactics 组件
- 3 人小队 point/flank/support
- flank 目标

---

## 5. 相关文件

- `scripts/raid/enemy_director.gd`
- `scripts/entities/enemy_tactics_component.gd`
- `scripts/data/enemy_tactics_data.gd`
- `scripts/entities/enemy.gd`
- `scripts/entities/enemy_states/enemy_ranged_attack_state.gd`
- `scenes/main.tscn`
- `data/tactics/scav_squad.tres`
- `data/enemies/ranged_scav_rifle_tactical.tres`
- `data/maps/graybox.tres`
