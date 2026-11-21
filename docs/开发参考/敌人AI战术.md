# 敌人 AI 战术

v1.40 实现模块化敌人战术。

---

## 1. 结构

```text
EnemyTacticsData（Resource）
EnemyTacticsComponent（Node）
  └── enemy.tscn 的 Tactics 节点
EnemyData
  ├── squad_id
  └── tactics: EnemyTacticsData
```

不改 `EnemyStateMachine` 的核心；状态机继续负责 idle/patrol/chase/search/attack，战术组件只提供**移动目标**。

---

## 2. 角色

同一 `squad_id`、在 `squad_radius` 内的敌人组成小队，按实例 id 排序分配：

| 角色 | 行为 |
|---|---|
| `point` | 正面追击/保持距离 |
| `flank` | 计算玩家侧翼点并移动 |
| `support` | 向玩家方向做射线找遮挡，站掩体 |

没有 `tactics` 的旧敌人行为完全不变。

---

## 3. 数据

`EnemyTacticsData`：

```gdscript
enabled
squad_radius
update_interval
cover_search_radius
cover_candidates
flank_distance
prefer_cover_roles
```

`EnemyData`：

```gdscript
squad_id: String
tactics: EnemyTacticsData
```

示例：

```text
data/tactics/scav_squad.tres
data/enemies/ranged_scav_rifle_tactical.tres
```

`ranged_scav_rifle_tactical` 已加入灰盒地图敌人池。

---

## 4. 接口

`EnemyTacticsComponent`：

```gdscript
get_move_target(default_target)
get_role_name()
has_cover()
get_cover_position()
```

`Enemy`：

```gdscript
move_towards_player()          # 使用战术目标
get_tactical_move_target(...)  # 远程攻击状态使用
```

远程攻击状态：

- 有侧翼/掩体目标时移动过去
- 同时继续面向玩家、射击
- 没有战术目标时保持原有“理想距离/后退”逻辑

---

## 5. 模块化扩展

已增加：

- 掩体标记：`enemy_cover` 组 Marker3D
- AI 导演：`EnemyDirector` 在存活敌人不足时补人
- 测试场：`main.tscn` 的 `Map/TacticalArena`

以后增加：

- 压制角色
- 撤退/换弹掩护
- 更复杂的 AI 导演（波次/压力曲线）
- 更多掩体标记

只需要：

1. 扩展 `Role` 和 `get_move_target`
2. 在 `EnemyTacticsData` 加参数
3. 状态机或 AI 导演读取组件

不需要改 Enemy 的移动/开火核心。详见 `docs/开发参考/AI导演与战术测试场.md`。

---

## 6. 测试

`EnemyTacticsRunner`（4 项）：

- 战术敌人配置了 `EnemyTacticsData`
- 敌人场景挂载 Tactics 组件
- 3 人小队分配 point/flank/support
- flank 角色有侧翼目标

---

## 7. 相关文件

- `scripts/data/enemy_tactics_data.gd`
- `scripts/entities/enemy_tactics_component.gd`
- `scripts/entities/enemy.gd`
- `scripts/entities/enemy_states/enemy_ranged_attack_state.gd`
- `scripts/data/enemy_data.gd`
- `scenes/entities/enemy.tscn`
- `data/tactics/scav_squad.tres`
- `data/enemies/ranged_scav_rifle_tactical.tres`
- `data/maps/graybox.tres`
