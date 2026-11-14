Project: Zero-G · 开发文档 v1.34
用途：本文档是项目的唯一权威参考。新对话或新开发者接手时，只需阅读本文档即可了解项目现状、架构决策、远期规划和后续路线，无需回溯历史对话。

项目定位：Godot 4.x 开发的 3D 第一人称搜打撤（Extraction Shooter）游戏。玩法闭环：基地准备 → 进入地图战斗与搜刮 → 到达撤离点带出战利品 → 死亡则按配置丢失携带物。
核心原则：数据与逻辑分离、场景与服务分离、事件驱动解耦、组件化预留升级空间、每个阶段结束游戏必须可运行。

目录
1. 项目概况与目标
2. 当前完成状态
3. 目录结构规范
4. 架构决策与核心模型
5. 系统设计与机制说明
6. 核心数据类规范
7. 远期系统规划与模块化预留
8. 实施路线
9. 附录：关键约定与已知坑（重中之重）

============================================================
变更摘要（接手必读）
============================================================
v1.34 修正角色档案的“改造”定义（本次）：
- 角色档案的“改造”改为身体变异 / 器官改造，不再显示武器改件
- 新增 BodyModifierData 分类（MUTATION / ORGAN / CYBERWARE）和 description/effect_text
- 新增 data/body_modifications/ 内容注册；Profile.body_modifications 存档
- Player 把已安装变异/器官写入 HealthComponent.body_modifiers
- 局内 Tab 的按钮改为“身体改造”；只显示身体改造页
- 局内隐藏总览/技能/等级：不能查看技能、等级
- 基地仍保留总览 / 技能 / 身体改造三页
- 新增示例：mut_iron_skin、organ_second_heart
- CharacterRunner 改为 23 项（身体改造、局内限制）
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 17、拖拽 10、武器 UI 18、近战 18、互动 11、配件图层 9、生命装备 28、角色档案 23 全部通过（416）

v1.33 角色档案 UI：
- HealthComponent 重写为 7 部位：头/胸/腹/左右手/左右腿
- 头/胸归零死亡；其他部位归零黑肢；黑肢继续受伤按比例转到胸
- 护甲按部位生效：头盔→头、身体→胸腹、手套→手、护腿→腿
- 人形敌人全部挂 HealthComponent，Enemy.take_damage 走部位系统
- 装备槽新增 hands / legs；保留 helmet / armor / rig（兼容存档和测试）
- 身体装备（armor）新增 covered_slots，可覆盖 head/hands/legs 并锁定这些槽
- 手/腿等非身体装备的 covered_slots 被忽略，不能覆盖其他部位
- 基地/局内装备 UI 显示被覆盖槽，拖入/装备会被拒绝
- 新增 BodyModifierData、EquipmentSlotData.Kind.CYBERWARE，为器官/义体/变异预留
- 新增 HealthEquipmentRunner 28 项测试
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 17、拖拽 10、武器 UI 18、近战 18、互动 11、配件图层 9、生命装备 28 全部通过（393）

v1.31 配件 2D 图层：
- 新增 AttachmentVisualData：按武器配置 frames/texture/offset/scale/z/behind/hide_on_animations
- AttachmentData 新增 visuals 数组；旧 weapon_overlay 保留兼容
- WeaponView 支持多个配件层：AnimatedSprite2D 或 Sprite2D
- 配件层跟随底枪 animation/frame 同步；没有 frames/texture 的配件不显示
- WeaponController._refresh_attachment_overlay 收集所有有美术的配件并重建图层
- 不再需要为配件组合画整套枪；3 个配件只是 3 层
- 新增 AttachmentVisualRunner 9 项测试
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 17、拖拽 10、武器 UI 18、近战 18、互动 11、配件图层 9 全部通过（365）

v1.30 互动提示 / 多物体选择 / 正式更名：
- 准星看向尸体/掉落物显示「按 E 互动：...」
- 多个可互动物体叠在一起时显示列表，滚轮切换，E 与选中项互动
- Player 改为球形查询收集多个目标 + World 射线遮挡；保留最近距离排序
- PickupItem/Enemy 新增 get_interact_label/get_interact_position；Enemy 仅尸体可互动
- 游戏正式更名：Project: Zero-G / 零重力计划
- project.godot config/name、主菜单标题/副标题、导出 preset/product_name 已更新
- 项目文件夹改为 D:\doomlike\Project Zero-G（Windows 不允许半角冒号）
- GitHub 目标仓库名 Project-Zero-G；本地 remote 已切到新 URL，需在网页端重命名仓库
- 用户存档/settings 已从旧 user data 目录迁移到 Project- Zero-G
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 17、拖拽 10、武器 UI 18、近战 18、互动 11 全部通过（356）

v1.29 音乐循环提前重置修复：
- 原因：导入 WAV 被压缩成 QOA/ADPCM（compress/mode=2），data.size 是压缩字节数，不是 PCM 帧数
- 旧 loop_end = data.size / bytes_per_frame 把 MoonlightIII 算成 4,798,424 帧，实际 11,880,000 帧
- 结果音乐播到约 100 秒就重置，而不是 247.5 秒
- 修复：MusicManager._prepare_loop_stream 用 get_length() * mix_rate 计算真实帧数
- 默认层/战斗层同时修复；新增 MusicRunner 回归检查
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 17、拖拽 10、武器 UI 18、近战 18 全部通过（345）

v1.28 武器快捷键 / 近战槽 / 近战技能：
- 武器槽扩展为 4 个：0/1 长枪，2 手枪（标签 pistol/手枪），3 近战
- 删除 weapon_1/2/3 输入动作；1~0 改为 WeaponState.hotkey 可配置快捷键
- Tab 武器槽新增「快捷键 x」按钮，可选 1~0 或清除；同一键互斥
- 快捷键跟武器实例走，随 WeaponState 存档
- 新增近战测试武器 data/weapons/melee_test_blade.tres
- 新游戏默认装备到近战槽；旧档可用 F1「给近战测试武器」
- WeaponData 新增 MELEE、is_pistol()/is_melee()、melee_damage/range/arc
- 近战攻击：相机前扇形、World 射线遮挡、伤害随近战等级成长
- 新增 data/skills/melee.tres；命中/击杀给近战经验
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 16、拖拽 10、武器 UI 18、近战 18 全部通过（344）

v1.27 地图制作指南合并：
- 合并旧《GridMap 地图制作指南》+《地图模板与场景复用》为 docs/地图制作指南.md
- 删除旧两份文档，所有引用改到新文档
- 内容更新到 v1.26：主菜单二级页、地图解锁只看 min_level、F1 刷怪、导出 all_resources/.remap、HUD 武器贴图等
- 新文档覆盖：模板复制、GridMap 调色板/MeshLibrary、玩家/敌人/巡逻/撤离/导航、MapData、测试、导出、检查清单和常见问题

v1.26 HUD 武器贴图 / 备弹 / 弹匣管理：
- HUD 新增当前武器 2D 贴图（WeaponIcon）+ 当前口径备弹（ReserveAmmoLabel）
- 贴图直接用 ItemData.icon；没有贴图时 HUD 为空
- 地面掉落物 PickupItem 有 icon 时显示 Sprite3D，无 icon 仍用灰盒；与 HUD 共用同一张图
- ItemData 已有 icon 字段，WeaponData/AmmoData/GearData/AttachmentData 等全部继承，无需另加接口
- 基地仓库/背包：武器右键可「退出弹匣」「装填」；同口径弹药拖到武器行可装填
- 局内 Tab：背包武器/武器槽同样支持右键退出/装填，弹药拖到武器行可装填
- 新增 WeaponAmmoRunner 18 项测试
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 16、拖拽 10、武器 UI 18 全部通过（326）

v1.25 主菜单二级页 / 新游戏选档 / 导出地图修复：
- 「开始游戏」进入二级页面：新游戏 / 继续游戏 / 载入游戏 / 返回
- 载入游戏从一级页移到二级页
- 新游戏可选 3 个存档栏位；已有存档弹「覆盖并开始」确认
- 继续游戏自动读取最近修改的存档栏位
- 导出修复：export_filter 改为 all_resources；动态资源在 PCK 中列成 xxx.tres.remap，ContentRegistry/MusicManager 扫描时去掉 .remap
- 导出 exe 现在能读到 2 张地图和 3 首 BGM
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 16、恢复 7、音乐 16、拖拽 10 全部通过

v1.24 音乐分组 / 物品拖拽 / F1 刷怪 / 地图等级：
- MusicTrackData 新增 scene_group（DEFAULT/LEVEL）+ priority；MoonlightIII 为关卡音乐
- Settings 新增 level_music_enabled（默认开）；关闭后进入 Raid 不切换当前音乐
- 设置菜单新增「关卡音乐 → 进入关卡时切换」开关
- 局内背包支持拖拽：拖到武器/护甲槽装备、拖回背包卸下、拖出面板丢弃、错误区域取消
- 武器槽也支持作为拖拽源；基地原有拖拽保留
- F1 调试面板新增「刷新敌人」按钮（清空并重新刷怪）
- 地图解锁改为只看 min_level；不再被旧 unlocked_maps 白名单挡住
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 13、恢复 6、音乐 16、拖拽 10 全部通过

v1.23 搜刮修复 / 音乐播放器 / 战斗音乐：
- 修复搜刮窗口暂停时按钮失效：LootWindow 改为 PROCESS_MODE_ALWAYS，并补 close() 给 UiState
- 修复搜刮 Esc：UiState 现在能正确调用 close_loot
- 新增 MusicPlayerPanel：主菜单 / 基地 / 局内暂停菜单都能选曲，名字显示音乐文件名
- MusicTrackData 新增 combat_stream + 战斗层音量/淡入淡出参数
- 新增 CombatDirector：任意敌人进入追击/攻击/搜索 -> 战斗状态；全脱战 -> 结束
- MusicManager 改成双音源：默认层 + 战斗层同时播放，进入战斗交叉淡化
- 没有 combat_stream 的曲目不启用战斗层；是否有战斗版在曲目开始时判定一次
- raid_theme 配置了占位战斗版 raid_combat_theme.wav（复制自默认版，替换即可）
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 11、恢复 4、音乐 13 全部通过

v1.22 空库存出击 / 敌人掉落调整：
- 取消“必须装备武器才能出击”的限制；空库存也能进图
- main.tscn 新增 GroundLoot：出生点附近地面放一把手枪 + 60 发 9mm
- 敌人士兵掉落的子弹改为按实际装备武器口径自动生成，不再用 ammo_drop_id
- 降低敌人掉落：子弹数量下调、战利品表 0~1 抽、移除表内子弹、护甲/头盔/弹挂按 equipment_drop_chance 概率保留（武器必掉）
- SaveSystem 写盘前自动留 profile_N.json.bak，降低坏档/误覆盖损失
- 新增 docs/敌人掉落与调整.md
- 测试：集成 82、手感 27、敌人 27、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 11、恢复 4 全部通过

v1.21 局内界面开关统一：
- 新增 UiState Autoload：统一处理 Raid 内暂停/鼠标/模态界面栈
- Esc：关闭最上层界面；没有界面时开关暂停菜单
- Tab：开关背包；F1：开关调试面板；两者也可被 Esc 关闭
- 背包/调试/搜刮/改装/物品详情/暂停菜单统一注册；任一面板打开时暂停游戏，关闭后恢复
- 修复“菜单没消失但角色能走”：调试/搜刮不再漏暂停；结算时强制关闭所有叠层
- 测试：集成 82、手感 27、敌人 26、P9 21、NPC 28、物品 28、标签 23、换弹 23、界面 11 全部通过

v1.20 阶段 B 改装配件：
- 新增 AttachmentData（静态数据，extends ItemData）+ ItemType.ATTACHMENT
- 配件纳入 ContentRegistry（data/attachments），Mod 可外部添加；每个配件可选 icon / weapon_overlay 美术
- 已安装配件迁到 WeaponState.installed_attachments（每把枪独立，随存档）
- 新增 AttachmentService：安装/卸载/有效标签/属性修正
- 新增 WeaponModPanel：局内右键武器槽 → 改装，安装从背包消耗、卸载退回
- 接入属性：人机功效 / 后坐倍率 / 射速倍率 / 弹匣容量
- 5 个示例配件：手枪枪托、连发组件、消音器、前握把、红点
- 测试：集成 82、手感 27、敌人 26、P9 21、NPC 28、物品 28、标签 23、换弹 23 全部通过

v1.19 阶段 A 架构清理（无功能变更）：
- 删除 ItemDatabase / NpcDatabase 两个兼容门面 Autoload，调用点统一走 ContentRegistry
- WeaponState 序列化收敛为 to_dict() / from_dict() / copy()，save/load/拷贝/克隆只写一处
- 移除 WeaponView 运行时改共享 SpriteFrames 的逻辑，改由 tools/add_reload_variants.gd 生成
- 技能纳入 ContentRegistry（data/skills 命名空间 + all_skills/get_skill），SkillSystem 从它读取
- 新增 GunfireService：玩家与敌人共用弹药解析/散布/子弹生成
- 测试：集成 82、手感 27、敌人 26、P9 21、NPC 28、物品 28、标签 14、换弹 23 全部通过

v1.18 武器标签 / 标签技能 / 多套换弹（本次）：
- 新增 12 个武器标签与同名技能：手枪/左轮/冲锋手枪/冲锋枪/卡宾/半自动/自动/栓动/精确射手/狙击/霰弹/轻机枪
- WeaponData 新增 tags / mod_tags / installed_mod_slots / mod_tag_exp_multiplier / skill_exp_per_shot
- WeaponModSlotData.granted_tags：已安装接口自动授予标签；手枪装枪托→卡宾，再装连发→冲锋枪
- 开火同时给基础标签 + 改装标签经验；改装标签默认 ×0.6
- 换弹动画规范：reload_empty / reload_tactical / reload_stage_1 / reload_stage_2，reload 为 fallback
- 两段式换弹阶段存进 WeaponState，切枪保留，切回继续
- 现有 pistol/rifle SpriteFrames 已复制 4 个换弹变体，等新素材替换
- 测试：集成 82、手感 27、敌人 26、P9 21、NPC 28、物品 28、标签 14、换弹 23 全部通过

v1.17 音效替换 / 子弹呼啸：
- 下载 CC0 音效：手枪/步枪枪声、手枪/步枪换弹、拉栓、子弹呼啸、弹壳落地
- WeaponData 新增 reload_sound / bolt_sound / bolt_action；AmmoData 新增 whiz_sound
- 玩家新增 ReloadPlayer / BoltPlayer；换弹和栓动开火接音效
- 远程敌人继续共用 WeaponData.shoot_sound（3D 定位）
- 敌人子弹 Projectile/WhizSound：靠近玩家 3m 内播放呼啸
- 旧 shoot.wav / shell_drop.wav 已移除，引用全部改到新文件
- 测试：集成 82、手感 27、敌人 26、P9 21、NPC 28、物品 28 全部通过

v1.16 武器数据 / 改装接口 / 敌人枪声：
- WeaponData 新增 ergonomics（人机功效）、modding_enabled、mod_slots
- 新增 WeaponModSlotData：每个接口独立 enabled + allowed_tags；手枪只开枪口，AK 开枪口/瞄具/握把
- 人机功效参与后坐力大小/回正和 2D 武器摆动（越高越稳）
- 新增 data/templates/weapon_template.tres 武器模板
- 远程敌人 ShootSound（AudioStreamPlayer3D）与玩家共用 WeaponData.shoot_sound
- 测试：集成 82、手感 21、敌人 25、P9 21、NPC 28、物品 27 全部通过

v1.15 物品右键菜单 / 详情 / 医疗效果：
- 新增 ItemUI（Autoload）：右键菜单“立即装备/卸下装备/查看/使用/丢弃”
- 新增物品详情二级界面：属性/数值/描述全部读 .tres 静态资源
- 覆盖：基地仓库/背包/武器槽/装备槽、局内 Tab 背包/装备槽、搜刮/商人查看
- 新增 ConsumableData：绷带回 20 / 医疗包回 50 / 急救针回 80；
  局内右键“使用”调用 HealthComponent.heal()
- 丢弃：局内生成灰色方块 + 名字 Label3D 的灰盒掉落物；基地直接删除
- 测试：集成 82、手感 16、敌人 24、P9 21、NPC 28、物品 26 全部通过

v1.14 P10-B 内容注册表扩展：
- ContentRegistry 现在也注册敌人 / 地图 / NPC / 掉落表 / 装备布局（core: 命名空间）
- 基地地图列表从 ContentRegistry.all_maps() 取，不再直接扫 data/maps
- MapData 新增 enemy_roster_ids（core:melee_scav 等）；RaidSession 从注册表解析刷怪池；
  旧 enemy_roster 字段仍兼容
- NpcDatabase 变成 ContentRegistry 的兼容门面，不再自己扫描
- 测试：集成 82、手感 16、敌人 24、P9 21、NPC 28 全部通过

v1.13 ContentRegistry / 命名空间 / 旧档兼容（P10-A）：
- 新增 ContentRegistry（Autoload）：物品注册为 core:xxx，短 id 作为别名
- ItemDatabase 变成兼容门面，旧代码调用方式不变
- 新存档写完整 item_id（core:pistol_m9）；旧存档短 id 继续可读
- weapon_state.loaded_ammo_id 也规范化；换弹逻辑仍用短 id 匹配背包
- 冲突规则：完整 id 重复拒绝；短 id 重复变歧义，必须用完整 id
- 文档：docs/ContentRegistry 与命名空间.md；Mod 规划更新 P10-A 状态
- 测试：集成 75、手感 16、敌人 24、P9 21、NPC 28 全部通过

v1.12 NPC 商人 / 好感度 / 立绘 / 医疗物品：
- 基地“商人”面板：两个 NPC —— 军需官（武器/弹药/装备）+ 医疗官（医疗/药品）
- 每个 NPC 独立好感度（Profile.npc_affinity）：交易 +1、成功撤离 +1；商品支持好感度/地图解锁
- 立绘占位框：NpcData.portrait 空时显示占位，美术资源到位后直接拖图替换
- 货架数据化：NpcData + NpcShopEntryData，data/npcs/*.tres；加 NPC/商品不需要改代码
- 新增医疗物品：绷带 bandage、急救针 stim_pack（v1.12 先做物品/商品；v1.15 已补使用回血）
- 移除旧的全局 ShopPanel，统一走 NPC 商人
- 测试：集成 70、手感 16、敌人 24、P9 21、NPC 28 全部通过

v1.11 Tab 装备背包 / P9 AI / 经济 / 护甲：
- Tab 面板合并：3 个武器槽（v1.28 扩展为 4 个）+ 服装/护甲槽 + 背包列表 + 容量/负重；双击背包装备武器
- AI 感知：视锥角度 + 世界遮挡 + 听觉（枪声半径 35 / 脚步半径 8）；EnemyData 新增视锥/听觉/搜索字段
- AI 行为：idle → patrol（enemy_patrol 点）→ chase → search（最后已知位置）→ attack；丢失目标会去查看
- 寻路：NavigationAgent3D + NavigationRegion3D 运行时矩形导航网格（模板/灰盒已带）
- 经济：Profile.currency；撤离津贴 = 50 + 带出估值×10%；基地商店（卖仓库/买全物品；v1.12 起改为 NPC 商人）；EconomyConfig 数据化
- 护甲：HealthComponent 接管玩家血量；减伤 = armor/(armor+50)，上限 75%；头 2× / 腿 0.75×
- 文档：docs/经济与商店.md；地图模板文档补充导航/巡逻
- 测试：集成 69、手感 16、敌人 24、P9 27 全部通过

v1.10 主菜单 / BGM / 场景复用 / 地图模板：
- 主菜单 scenes/ui/main_menu.tscn：开始游戏（0 号档）、载入游戏、设置、退出；启动场景改为它
- BGM：MusicManager（Autoload）+ MusicTrackData（data/music/*.tres）+ Music 总线；
  主菜单/基地/Raid 各一首占位氛围音（audio/music/*.wav），带交叉淡入淡出
- 设置面板修复并生效：全屏遮罩、音量滑条 0~100%、数值显示、打开时从 Settings 刷新；
  音乐音量直接控制 Music 总线，改动立即生效并保存
- 场景复用：HUD 拆成 scenes/ui/hud.tscn；局内 UI 总成 scenes/ui/raid_ui.tscn；
  main.tscn 只保留世界/玩家/刷怪点/撤离点/RaidSession/RaidUI
- 地图模板：scenes/maps/map_template.tscn（光照/地板/玩家/刷新点/撤离点/UI），新地图复制它
- 文档：docs/如何添加BGM.md、docs/地图制作指南.md
- 测试：集成 75 项、手感 16 项、敌人 24 项全部通过

v1.9 动画 / P9 刷怪 / 掉落表 / 文档：
- 子弹惯性修复：WeaponController.inherit_player_velocity 默认改为 0.0；子弹只按开火瞬间准星方向 + 重力飞，
  不再叠加玩家横移速度（实测玩家 vx=-4.95 时子弹 |vx|=0）
- 开火动画：每次开火都从 fire 第 0 帧重播，上一枪没播完也不会卡在中间
- 换弹动画：播放速度按 reload_time 自动缩放（动画总时长 / reload_time），动画结束点 = 换弹结束点
- P9 动态刷怪：MapData 增加 enemy_scene / enemy_roster / min_spawn_distance；RaidSession 从 enemy_spawn 组的 Marker3D 刷怪
- P9 掉落表：LootEntryData + 重写 LootTableData + LootService；敌人死亡按权重掉落并合并到尸体
- 文档：新增 docs/如何添加武器和物品.md、docs/Mod 支持规划.md（Mod 只规划，不落地）
- 测试：集成 46 项、手感 16 项、敌人 24 项全部通过

v1.8 地图工具 / 装备栏 / 敌人 AI：
- GridMap 工具：本地编辑器插件 addons/gridmap_tools（调色板场景 -> MeshLibrary），
  调色板 + 地图模板 + 独立文档 docs/地图制作指南.md
- 通用装备栏：EquipmentSlotData / EquipmentLayoutData / GearData / EquipmentComponent；
  玩家有了“服装/护甲”槽（防弹衣/头盔/弹挂），人形敌人也有完整装备栏；搜刮 UI 新增“装备栏”区
- 两种敌人：紫色近战（melee_scav）继续追人；新增黄色远程（ranged_scav_rifle / ranged_scav_pistol），
  使用现有的 rifle_ak / pistol_m9 射击，死亡后武器/护甲可搜刮
- 敌人 AI 改为状态机：EnemyStateMachine + idle / chase / attack_melee / attack_ranged / dead 五个状态脚本
- 新增数据：data/enemies/*.tres、data/equipment/*.tres、data/gridmap/space_station_meshlib.tres
- 测试：集成 46 项、手感 12 项、敌人 17 项全部通过

v1.7 射击手感：
- 2D 武器摆动：移动 bob + 转视角 sway + 待机呼吸，参数全部在 Inspector 里
- 后坐力：拆成 RecoilComponent（相机）+ WeaponSway（视觉），每把枪的后坐力数值写在 data/weapons/*.tres
- 新增文件：scripts/entities/recoil_component.gd、scripts/entities/weapon_sway.gd

v1.6 / P8 基地场景：
- 基地场景 scenes/base.tscn + scripts/base/（仓库 / 3 武器槽 / 背包 / 地图出击 / 存读档）
- 基地与暂停菜单共用 scenes/ui/save_load_panel.tscn；基地武器槽 scenes/ui/weapon_slot.tscn
- Raid 结算界面 scenes/ui/raid_result_menu.tscn（撤离成功 / 阵亡 / 超时 / 放弃共用）
- 地图资源 data/maps/graybox.tres（MapData，指向 main.tscn）
- 技能等级/经验写入 Profile.skills，跨局保留
- 存档新增 weapon_state.current_durability；ItemDatabase 支持按口径查弹药 id
- 删除 scenes/ui/game_over_menu.tscn 与 scripts/ui/game_over_menu.gd（被 RaidResultMenu 取代）
- 修复：撤离成功没有 sync_from_world 导致战利品丢失；撤离点摆在出生点；免费测试手枪；
		HUD 容量/负重文字重叠；技能不持久化；Inventory 位置不对

============================================================
1. 项目概况与目标
============================================================
项目 | 内容
引擎 | Godot 4.7.2 stable（Forward+，Windows D3D12）
语言 | GDScript（缩进用 Tab）
渲染 | 3D 世界 + 屏幕空间 2D 武器序列帧
投射物 | 真实 3D 投射物（CharacterBody3D + move_and_collide）
输入 | 键鼠（WASD + 鼠标）
目标平台 | PC
启动场景 | res://scenes/ui/main_menu.tscn（主菜单）
当前阶段 | P8 + v1.7 手感 + v1.8（GridMap / 装备栏 / 敌人 AI）+ v1.9（动画 / 刷怪 / 掉落表）+ v1.10（主菜单 / BGM / 场景复用 / 地图模板）+ v1.11（Tab 装备背包 / AI 感知巡逻 / 经济 / 护甲）+ v1.12（NPC 商人 / 好感度 / 立绘）+ v1.13（ContentRegistry / 命名空间）+ v1.14（P10-B 内容注册）+ v1.15（物品右键 / 详情 / 医疗）+ v1.16（武器数据 / 改装接口 / 敌人枪声）+ v1.17（音效替换 / 子弹呼啸）+ v1.18（武器标签 / 标签技能 / 多套换弹）+ v1.19（阶段 A 架构清理）+ v1.20（阶段 B 改装配件）+ v1.21（局内界面开关统一）+ v1.22（空库存出击 / 敌人掉落调整）+ v1.23（搜刮修复 / 音乐播放器 / 战斗音乐）+ v1.24（音乐分组 / 物品拖拽 / F1 刷怪 / 地图等级）+ v1.25（主菜单二级页 / 新游戏选档 / 导出地图修复）+ v1.26（HUD 武器贴图 / 备弹 / 弹匣管理）+ v1.27（地图制作指南合并）+ v1.28（武器快捷键 / 近战槽 / 近战技能）+ v1.29（音乐循环修复）+ v1.30（互动提示 / 多物体选择 / 更名 Project: Zero-G）+ v1.31（配件 2D 图层）+ v1.32（塔科夫式部位生命 / 头身手脚装备 / body 覆盖）+ v1.33（角色档案：等级/技能/改造）+ v1.34（角色改造改为身体变异/器官，局内隐藏等级/技能）已完成，等待验收

玩法核心循环：
基地（纯 UI）→ 整备装备/背包 → 选择地图 → 出击（进入 Raid）→ 战斗/搜刮/管理背包 →
撤离点停留 N 秒 → 撤离成功带出战利品返回基地 → 若阵亡/超时/放弃则丢失本局获得物并回滚档案。

============================================================
2. 当前完成状态
============================================================
模块 | 状态 | 说明
基础战斗 (P1) | ✅ | 第一人称移动、鼠标视角、跳跃、单一总血量、受伤、死亡、暂停/重开菜单
数据层 (P1) | ✅ | ItemData / WeaponData / AmmoData / GearData / ItemStack / WeaponState / Profile / EnemyData / SkillData / MapData / LootTableData / LootEntryData / EquipmentSlotData / EquipmentLayoutData
服务层 (P2) | ✅ | SaveSystem（多槽位 JSON）/ ContentRegistry（命名空间注册）/ ItemDatabase（兼容门面）/ GameState（档案 + Raid 事务）/ SceneManager / LootService
背包系统 (P3) | ✅ | Inventory（容积 + 负重双限制），挂在 player.tscn，HUD 显示进度
3槽位武器 (P4) | ✅ | WeaponController 使用 Array[ItemStack]，0/1 长枪、2 短枪；换弹扣背包弹药并记录 loaded_ammo_id
拾取与丢弃 (P4) | ✅ | PickupItem 物理掉落物，G 丢弃，准星射线 E 拾取（槽满进背包）
交互 UI (P4) | ✅ | Tab 背包面板，F1 开发者测试面板（仅 Raid 场景）
搜刮系统 (P5) | ✅ | 敌人死亡变尸体（Layer 5 号位 = 16），携带 carried_items，E 呼出双栏 UI
技能系统 (P6) | ✅ | SkillSystem + SkillData；搜刮/开火/换弹/命中/击杀加经验；总等级 = 各技能等级之和；P8 起持久化
Raid 外壳 (P7) | ✅ | RaidSession 计时、ExtractionZone 撤离、存档 Commit/Rollback
存档进阶 (P7) | ✅ | 3 栏位、保存弹匣子弹 id、sync_from_world、修复深拷贝引用
基地与整备 (P8) | ✅ | 仓库 / 3 武器槽 / 背包容量校验、单击与拖拽转移、地图选择与出击、基地内多栏位存读档、设置
撤离闭环 (P8) | ✅ | 撤离成功提交战利品；阵亡/超时/放弃回滚；统一结算界面；一键返回基地
HUD (P8) | ✅ | Raid 倒计时（最后 60 秒变红）、撤离进度提示；修复容量/负重文字重叠
射击手感 (v1.7) | ✅ | 移动/视角/待机武器摆动、数据驱动的相机后坐力 + 2D 视觉后坐
GridMap 工具 (v1.8) | ✅ | 编辑器插件：调色板场景生成 MeshLibrary；地图模板；独立使用文档
装备栏 (v1.8) | ✅ | 玩家服装/护甲槽 + 敌人完整装备栏；拖拽/单击装备；搜刮尸体装备；存档持久化
敌人 AI (v1.8) | ✅ | 状态机（idle/chase/attack_melee/attack_ranged/dead）；紫色近战 + 黄色远程（步枪/手枪）
远程战斗 (v1.8) | ✅ | 远程敌人用现有武器射击、消耗弹匣、换弹、子弹只伤害玩家；死亡掉落武器与弹药
动画同步 (v1.9) | ✅ | 连射时 fire 从第 0 帧重播；reload 播放速度按 reload_time 自动缩放
子弹惯性 (v1.9) | ✅ | 默认不继承玩家横移速度，只按准星方向 + 重力飞
动态刷怪 (v1.9) | ✅ | MapData 数量/敌人池 + 场景 Marker3D 刷新点；RaidSession 随机刷 3~5 个
掉落表 (v1.9) | ✅ | LootEntryData / 权重 / 数量范围 / 必掉；LootService 结算；敌人死亡掉落
内容文档 (v1.9) | ✅ | docs/如何添加武器和物品.md；docs/Mod 支持规划.md（规划，不落地）
主菜单 (v1.10) | ✅ | 开始游戏 / 载入游戏 / 设置 / 退出；启动进入主菜单，基地可返回
BGM 系统 (v1.10) | ✅ | MusicManager + MusicTrackData，交叉淡入淡出；菜单/基地/Raid 各一首
设置生效 (v1.10) | ✅ | 全屏遮罩、音量 0~100%、数值显示、打开刷新；音乐音量控制 Music 总线
场景复用 (v1.10) | ✅ | HUD 独立场景、RaidUI 总成；main.tscn 只保留世界/玩家/刷怪/撤离
地图模板 (v1.10) | ✅ | scenes/maps/map_template.tscn，新地图复制模板
地图/音乐文档 (v1.10) | ✅ | docs/地图制作指南.md、docs/如何添加BGM.md
Tab 装备+背包 (v1.11) | ✅ | 3 武器槽 + 服装/护甲槽 + 背包列表；双击武器装备
AI 感知/巡逻/搜索 (v1.11) | ✅ | 视锥 + 遮挡 + 听觉；巡逻点、最后已知位置、搜索状态
AI 寻路 (v1.11) | ✅ | NavigationAgent3D + 运行时矩形导航网格；无网格退回直线
经济/商店 (v1.11) | ✅ | 货币、撤离津贴、基地买卖；EconomyConfig 可调
生命/护甲 (v1.11) | ✅ | HealthComponent；护甲减伤、头/腿倍率
经济文档 (v1.11) | ✅ | docs/经济与商店.md
NPC 商人 (v1.12) | ✅ | 军需官 / 医疗官，独立货架、好感度、立绘占位
NPC 数据化 (v1.12) | ✅ | NpcData + NpcShopEntryData + NpcDatabase；data/npcs
医疗物品 (v1.12) | ✅ | bandage / stim_pack（v1.15 已补 ConsumableData 使用回血）
NPC 文档 (v1.12) | ✅ | docs/NPC商人与好感度.md
ContentRegistry (v1.13) | ✅ | core: 命名空间、短 id 别名、完整 id 存档
旧档兼容 (v1.13) | ✅ | 旧短 item_id 可读；新档完整 id
ContentRegistry 文档 (v1.13) | ✅ | docs/ContentRegistry 与命名空间.md
内容注册表扩展 (v1.14) | ✅ | 敌人/地图/NPC/掉落/装备布局注册（P10-B）
地图列表注册表化 (v1.14) | ✅ | 基地从 ContentRegistry.all_maps() 取地图
刷怪池 ID 化 (v1.14) | ✅ | MapData.enemy_roster_ids + ContentRegistry 解析；旧 roster 兼容
NpcDatabase 门面 (v1.14) | ✅ | 不再自己扫描，委托 ContentRegistry
物品右键菜单 (v1.15) | ✅ | 装备/卸下、查看、使用、丢弃；基地 + 局内 Tab
物品详情 (v1.15) | ✅ | 属性/数值/描述读静态资源
医疗消耗品 (v1.15) | ✅ | ConsumableData + HealthComponent.heal；三种医疗品
灰盒丢弃 (v1.15) | ✅ | 局内 PickupItem 灰块 + 名字标签；基地删除
物品文档 (v1.15) | ✅ | docs/物品右键菜单与消耗品.md
武器数据/改装 (v1.16) | ✅ | 人机功效、改装接口开关、武器模板
敌人共用枪声 (v1.16) | ✅ | AudioStreamPlayer3D 播 WeaponData.shoot_sound
武器文档 (v1.16) | ✅ | docs/武器数据与改装接口.md
音效替换 (v1.17) | ✅ | 枪声/换弹/拉栓/呼啸/弹壳，CC0 来源记录
子弹呼啸 (v1.17) | ✅ | AmmoData.whiz_sound + Projectile/WhizSound（敌人子弹）
音效文档 (v1.17) | ✅ | docs/音效来源与许可.md
武器标签 (v1.18) | ✅ | 12 个标签 + 同名技能；配件 granted_tags（v1.20）
标签经验 (v1.18) | ✅ | 基础标签 ×1.0 / 改装标签 ×0.6
多套换弹 (v1.18) | ✅ | 空仓/战术/两段式；切枪保留阶段
标签/换弹文档 (v1.18) | ✅ | docs/武器标签、技能与换弹动画.md
改装配件 (v1.20) | ✅ | AttachmentData + AttachmentService + WeaponModPanel
配件文档 (v1.20) | ✅ | docs/配件系统与改装.md
界面开关统一 (v1.21) | ✅ | UiState：Esc/Tab/F1 开关 + 打开即暂停
空库存出击 (v1.22) | ✅ | 取消出击武器限制 + GroundLoot 地面补给
敌人掉落调整 (v1.22) | ✅ | 子弹跟随武器口径、掉落量下调、装备掉率
掉落调整文档 (v1.22) | ✅ | docs/敌人掉落与调整.md
搜刮修复 (v1.23) | ✅ | LootWindow ALWAYS + close() + Esc
音乐播放器 (v1.23) | ✅ | 主菜单/基地/暂停菜单选曲，显示文件名
战斗音乐 (v1.23) | ✅ | CombatDirector + 默认/战斗双音源淡入淡出
音乐文档 (v1.23) | ✅ | docs/音乐播放器与战斗音乐.md
音乐分组 (v1.24) | ✅ | DEFAULT/LEVEL 分组 + 关卡音乐开关
物品拖拽 (v1.24) | ✅ | 装备/卸下/拖出丢弃/错误取消
F1 刷怪 (v1.24) | ✅ | 调试面板一键清空并重刷
地图等级修复 (v1.24) | ✅ | 解锁只看 min_level
拖拽文档 (v1.24) | ✅ | docs/物品拖拽.md
主菜单二级页 (v1.25) | ✅ | 新游戏/继续/载入 + 选档 + 覆盖确认
导出地图修复 (v1.25) | ✅ | all_resources + .remap 扫描
主菜单文档 (v1.25) | ✅ | docs/主菜单与存档.md
导出文档 (v1.25) | ✅ | docs/导出地图与资源.md
HUD 武器贴图 (v1.26) | ✅ | WeaponIcon + 备弹 + 掉落物共用 icon
弹匣管理 (v1.26) | ✅ | 仓库/背包右键退出/装填 + 拖拽装填
武器文档 (v1.26) | ✅ | docs/武器贴图与弹匣管理.md
下一步建议 (v1.26) | ✅ | docs/下一步建议.md
武器快捷键/近战 (v1.28) | ✅ | 1~0 可配置 + 近战槽/临时武器/近战技能
武器快捷键文档 (v1.28) | ✅ | docs/武器快捷键与近战.md
音乐循环修复 (v1.29) | ✅ | 压缩 WAV 用真实时长计算 loop_end
互动提示/多选 (v1.30) | ✅ | E 提示 + 滚轮选择菜单
正式更名 (v1.30) | ✅ | Project: Zero-G / 零重力计划
互动文档 (v1.30) | ✅ | docs/互动提示与多物体选择.md
配件 2D 图层 (v1.31) | ✅ | 多层 frames/texture，无美术不显示
配件图层文档 (v1.31) | ✅ | docs/配件2D图层.md
部位生命/装备覆盖 (v1.32) | ✅ | 7 部位 + 头身手脚 + body 覆盖
生命装备文档 (v1.32) | ✅ | docs/部位生命与装备覆盖.md
角色档案 (v1.33) | ✅ | 等级/技能/身体改造，基地+Tab 入口
角色文档 (v1.33) | ✅ | docs/角色档案.md
角色“改造”修正 (v1.34) | ✅ | 只显示身体变异/器官，局内隐藏等级/技能
地图制作指南合并 (v1.27) | ✅ | docs/地图制作指南.md（唯一地图指南）

============================================================
3. 目录结构规范
============================================================
res://
├── addons/gridmap_tools/           # ★ GridMap 编辑器插件（调色板 -> MeshLibrary）
├── docs/
│   ├── 地图制作指南.md
│   ├── 如何添加武器和物品.md
│   ├── 如何添加BGM.md
│   ├── 经济与商店.md
│   ├── NPC商人与好感度.md
│   ├── ContentRegistry 与命名空间.md
│   ├── 物品右键菜单与消耗品.md
│   ├── 武器数据与改装接口.md
│   ├── 武器标签、技能与换弹动画.md
│   ├── 配件系统与改装.md
│   ├── 敌人掉落与调整.md
│   ├── 音乐播放器与战斗音乐.md
│   ├── 物品拖拽.md
│   ├── 主菜单与存档.md
│   ├── 导出地图与资源.md
│   ├── 武器贴图与弹匣管理.md
│   ├── 武器快捷键与近战.md
│   ├── 互动提示与多物体选择.md
│   ├── 配件2D图层.md
│   ├── 部位生命与装备覆盖.md
│   ├── 角色档案.md
│   ├── 下一步建议.md
│   ├── 音效来源与许可.md
│   └── Mod 支持规划.md
├── tools/build_gridmap_meshlib.gd  # 命令行生成 MeshLibrary
├── tools/add_reload_variants.gd    # 批量补换弹动画变体（v1.19）
├── scenes/
│   ├── base.tscn                   # ★ 基地（纯 UI），出击/主菜单
│   ├── main.tscn                   # 灰盒 Raid 地图（世界 + Player + 刷新点 + RaidUI + RaidSession + 撤离点）
│   ├── maps/map_template.tscn      # ★ 新地图模板（复制它做新图）
│   ├── map_kit/                    # ★ GridMap 调色板与网格模板
│   │   ├── space_station_palette.tscn
│   │   └── gridmap_template.tscn
│   ├── entities/
│   │   ├── player.tscn             # 玩家（Head/Camera/InteractRay/WeaponController/SkillSystem/Inventory/RecoilComponent/EquipmentComponent）
│   │   ├── enemy.tscn              # 敌人（StateMachine + EquipmentComponent，数据驱动）
│   │   ├── pickup_item.tscn        # 地上的掉落物（RigidBody3D）
│   │   ├── projectile.tscn         # 子弹
│   │   ├── impact.tscn             # 命中粒子（子节点必须叫 Particles）
│   │   └── extraction_zone.tscn    # 撤离点（Area3D）
│   ├── ui/
│   │   ├── main_menu.tscn          # ★ 主菜单（项目启动场景）
│   │   ├── hud.tscn                # ★ 局内 HUD（从 main.tscn 拆出）
│   │   ├── raid_ui.tscn            # ★ 局内 UI 总成（HUD+暂停+结算+背包+搜刮+F1）
│   │   ├── pause_menu.tscn         # 暂停菜单（内含 SavePanel 与 SettingsMenu）
│   │   ├── save_load_panel.tscn    # ★ 可复用存档栏位面板（基地 + 暂停菜单）
│   │   ├── weapon_slot.tscn        # ★ 基地武器槽（单击卸下 / 拖入装备）
│   │   ├── gear_slot.tscn          # ★ 服装/护甲槽（数据驱动）
│   │   ├── raid_result_menu.tscn   # ★ Raid 结算（成功/失败共用）
│   │   ├── settings_menu.tscn      # 设置（音量/灵敏度/全屏，立即生效）
│   │   ├── inventory_panel.tscn    # Tab 装备 + 背包（v1.11；v1.24 拖拽）
│   │   ├── item_info_panel.tscn    # ★ 物品详情二级界面（v1.15）
│   │   ├── merchant_panel.tscn     # ★ NPC 商人面板（立绘/好感度/货架，v1.12）
│   │   ├── loot_window.tscn        # 搜刮双栏 UI（含装备栏）
│   │   └── debug_panel.tscn        # F1 测试面板（只在 Raid 场景存在）
├── scripts/
│   ├── base/
│   │   ├── base_screen.gd          # 基地主逻辑：仓库/槽位/装备栏/背包/地图/出击/存读档
│   │   ├── base_item_row.gd        # 仓库/背包里的一行物品（单击转移 + 拖拽源）
│   │   ├── weapon_slot.gd          # 武器槽（单击卸下 + 拖拽目标）
│   │   ├── gear_slot_view.gd       # ★ 装备栏槽位 UI（拖入/卸下）
│   │   └── item_drop_zone.gd       # 容器投放区（stash / backpack）
│   ├── data/
│   │   ├── item_data.gd / weapon_data.gd / ammo_data.gd / gear_data.gd
│   │   ├── weapon_mod_slot_data.gd  # ★ 武器改装接口（v1.16）
│   │   ├── attachment_data.gd        # ★ 改装配件（v1.20）
│   │   ├── item_stack.gd / weapon_state.gd / profile.gd
│   │   ├── enemy_data.gd / skill_data.gd / map_data.gd
│   │   ├── equipment_slot_data.gd / equipment_layout_data.gd
│   │   ├── loot_table_data.gd / loot_entry_data.gd / loadout_data.gd
│   │   ├── economy_config.gd      # ★ 经济参数（v1.11）
│   │   ├── npc_data.gd / npc_shop_entry_data.gd  # ★ NPC 与货架（v1.12）
│   │   ├── consumable_data.gd      # ★ 消耗品/医疗（v1.15）
│   │   └── music_track_data.gd     # ★ BGM 曲目数据（v1.10）
│   ├── services/
│   │   ├── event_bus.gd / settings.gd / save_system.gd
│   │   ├── content_registry.gd      # ★ 命名空间/别名 + 内容扫描（Autoload，v1.13/v1.19）
│   │   ├── game_state.gd / scene_manager.gd
│   │   ├── loot_service.gd         # ★ 掉落表结算（v1.9）
│   │   ├── gunfire_service.gd      # ★ 玩家/敌人共用枪械核心（v1.19）
│   │   ├── attachment_service.gd   # ★ 配件安装/卸载/标签/属性（v1.20）
│   │   ├── ui_state.gd             # ★ Raid 界面栈/暂停/鼠标（Autoload，v1.21）
│   │   ├── music_manager.gd        # ★ BGM 管理（Autoload，v1.10/v1.23 双音源）
│   │   ├── combat_director.gd      # ★ 战斗状态判定（Autoload，v1.23）
│   │   ├── economy.gd              # ★ 价格/撤离津贴（v1.11）
│   │   └── item_ui.gd              # ★ 右键菜单/详情（Autoload，v1.15）
│   ├── raid/
│   │   ├── inventory.gd            # 背包核心（容积/负重/add/remove）
│   │   ├── raid_session.gd         # Raid 计时、结算、动态刷怪
│   │   ├── ground_loot_spawner.gd  # ★ 测试图地面补给（v1.22）
│   │   ├── skill_system.gd         # 技能组件（导入/导出 Profile.skills）
│   │   └── equipment_component.gd  # ★ 通用装备栏组件（玩家 / 敌人共用）
│   ├── entities/
│   │   ├── player.gd / enemy.gd / pickup_item.gd / projectile.gd / impact.gd
│   │   ├── extraction_zone.gd      # 撤离点（P8 从 scenes/entities 移到 scripts/entities）
│   │   ├── weapon_controller.gd    # 开火/换弹/切枪/丢弃；后坐力与子弹
│   │   ├── weapon_view.gd          # 2D 武器动画（fire 重播 / reload 缩放）
│   │   ├── weapon_sway.gd          # ★ 2D 武器手感：移动摆动/视角晃动/呼吸/视觉后坐
│   │   ├── recoil_component.gd     # ★ 相机后坐力组件（挂在 Player 下）
│   │   ├── health_component.gd     # ★ 生命/护甲/部位组件（v1.11）
│   │   ├── enemy_perception.gd     # ★ 视锥/遮挡/听觉（v1.11）
│   │   ├── enemy_state_machine.gd  # ★ 敌人状态机
│   │   └── enemy_states/           # ★ idle / patrol / chase / search / attack_melee / attack_ranged / dead
│   ├── map/nav_region.gd           # ★ 运行时矩形导航网格（v1.11）
│   ├── ui/                         # main_menu / hud / raid_ui / pause_menu / save_load_panel / raid_result_menu / settings_menu / inventory_panel / item_info_panel / merchant_panel / loot_window / debug_panel
│   └── game_manager.gd             # Raid 场景内的暂停/恢复输入
├── data/
│   ├── items/                      # ammo / medkit / bandage / stim_pack / armor_plate / helmet_scav / rig_small
│   ├── weapons/                    # pistol.tres / rifle.tres（后坐力/人机功效/改装接口）+ frames/
│   ├── attachments/                # ★ 改装配件（AttachmentData，v1.20）
│   ├── templates/                  # ★ weapon_template.tres（复制做新武器，不参与注册）
│   ├── skills/                     # shooting/reloading/looting + 12 个武器标签技能
│   ├── maps/                       # graybox.tres（MapData -> main.tscn）
│   ├── equipment/                  # player_layout.tres / humanoid_layout.tres
│   ├── enemies/                    # melee_scav / ranged_scav_rifle / ranged_scav_pistol
│   ├── npcs/                       # ★ quartermaster / medic + entries/*
│   ├── loot/                       # loot_scav_common / loot_scav_rifle / loot_scav_pistol
│   ├── economy/                    # ★ economy.tres（买卖比例/撤离津贴）
│   ├── music/                      # ★ menu_theme / base_theme（默认）+ MoonlightIII（关卡，含战斗版）
│   └── gridmap/                    # space_station_meshlib.tres（GridMap 调色板）
├── audio/
│   ├── sfx/                        # ★ pistol/rifle shot、reload、bolt、whiz、shell、hit/hurt/kill
│   └── music/                      # ★ BGM 音频（含 moonlight3loop / moonlight3loop_battle）

============================================================
4. 架构决策与核心模型
============================================================
4.1 三层分离
层 | 职责 | 生命周期
静态数据层（Resource 类 + .tres） | 描述“物品/武器/技能/地图/敌人/装备栏是什么”，运行时不修改 | 全局文件
运行时服务层（Autoload） | 持有 Profile、存档、场景切换、全局事件、掉落结算 | 跨场景
场景层（基地 / Raid） | 玩法、UI、临时状态 | 单次场景

4.2 唯一真相源：Profile
玩家所有持久数据（仓库 stash、装备 equipped_weapons、背包 backpack、服装/护甲 equipment、技能 skills、解锁地图、货币、统计）都放在一个 Profile 对象里，由 GameState 持有，由 SaveSystem 序列化到 user://profile_<slot>.json。
基地是 Profile 的“编辑器”；Raid 是 Profile 的“事务”。

4.3 Raid 事务模型
进图（基地点“出击”）：
  1. base_screen 先把整备结果 flush 到磁盘（当前栏位）
  2. GameState.begin_raid(map, slot)：current_map = map；深拷贝 Profile 到内存快照；写磁盘备份；_raid_kills 清零
局内：只改运行时内存（玩家 Inventory / WeaponController / SkillSystem / EquipmentComponent），不写盘
撤离成功：RaidSession → GameState.finish_raid(true)
  → sync_from_world()：把玩家背包、武器槽（含弹匣/子弹 id/耐久）、服装护甲、技能写回 Profile
  → 统计 raids+1、extractions+1、kills+本局击杀
  → SaveSystem.save() 提交到进图时使用的栏位，丢弃快照
阵亡 / 超时 / 放弃：GameState.finish_raid(false)
  → 用内存快照深拷贝覆盖 Profile（本局获得物全部丢失）
  → 统计 raids+1、kills+本局击杀（失败也计数，但不加 extractions）
  → 写盘
结算：RaidSession 找到 raid_result 组节点并 show_result(success, reason, summary)，游戏暂停
返回基地：结算界面按钮 → 解除暂停 → SceneManager.change_scene(res://scenes/base.tscn)

关键 API（scripts/services/game_state.gd）：
  begin_raid(map: MapData, slot: int = -1) -> bool
  finish_raid(success: bool) -> Dictionary   # {success, items, value, kills, raids, extractions}
  sync_from_world() -> void
  snapshot() / rollback() / has_snapshot()
  active_save_slot: int

4.4 事件驱动解耦
跨场景、跨模块通信全部通过 EventBus（Autoload）。同一模块内部的父子节点用直接引用。
全局信号必须加 @warning_ignore("unused_signal")。
信号表：enemy_hit / enemy_killed / player_died / resume_requested / quit_requested /
		skill_exp_gained / skill_leveled_up / abandon_raid_requested

4.5 物品统一模型
武器是物品：WeaponData extends ItemData；子弹也是物品：AmmoData extends ItemData；
可穿戴装备：GearData extends ItemData。
所有可拾取物统一用 ItemStack（item + count + weapon_state）。
WeaponState 存 magazine_ammo / loaded_ammo_id / current_durability / reload_stage / installed_attachments，随武器一起转移与存档。

4.6 Autoload 注册顺序（极其重要，不可更改）
1 EventBus
2 Settings
3 SaveSystem
4 ContentRegistry（扫描物品/武器/敌人/地图/NPC/掉落/装备/技能，负责命名空间与别名）
5 GameState（依赖 SaveSystem + ContentRegistry）
6 SceneManager
7 MusicManager（BGM 扫描 + 默认/战斗双音源交叉淡化，依赖 Settings 的音量总线）
8 CombatDirector（Raid 敌人战斗状态 -> EventBus.combat_state_changed，v1.23）
9 Economy（价格/撤离津贴，读取 data/economy/economy.tres）
10 ItemUI（右键菜单 + 物品详情，v1.15）
11 UiState（Raid 界面栈 / Esc·Tab·F1 开关 / 暂停与鼠标，v1.21）
（LootService / GunfireService / AttachmentService 是 class_name 静态服务，不是 Autoload；测试副本会额外挂 TestRunner/FeelRunner/EnemyRunner/P9Runner/NpcRunner/ItemRunner/TagRunner/ReloadRunner/UiRunner/RecoveryRunner/MusicRunner/DragRunner/WeaponAmmoRunner/MeleeRunner/InteractionRunner/AttachmentVisualRunner/HealthEquipmentRunner/CharacterRunner）

4.7 基地数据流
profile.stash（仓库，无上限）  ⇄  profile.equipped_weapons[0..2]（武器槽）
profile.stash                  ⇄  profile.backpack（受 Inventory 容积/负重限制）
profile.stash / backpack       ⇄  profile.equipment（服装/护甲槽，受 EquipmentLayoutData 限制）
base.tscn 里的 BackpackModel 是一个 container_type = PLAYER_BACKPACK 的 Inventory 节点，
base_screen 所有增删都走它的 add()/remove_from_index()，再同步回 profile.backpack。
任何改动只标记 _dirty（标题显示“有未保存改动”），真正的写盘发生在：出击 / 退出 / 打开存档面板 / 手动保存 / 关窗口。

============================================================
5. 系统设计与机制说明
============================================================
5.1 碰撞层配置（值都是“位值”，不是层号）
层号 | 名称 | 位值 | 说明
1 | player | 1 | 玩家
2 | enemy | 2 | 敌人（活着）
3 | world | 4 | 地形墙壁/地板
4 | projectile | 8 | 子弹
5 | interactable | 16 | 可交互物 / 掉落物 / 尸体 / 撤离点

对象设置（与当前工程一致）：
Player: Layer=1 / Mask=1+4=5
Enemy（活着）: Layer=2 / Mask=1+4=5
Enemy（尸体）: 代码把 Layer 切到 5 号位（16）、Mask=4，并加入 lootable 组
玩家 Projectile: Layer=8 / Mask=2+4=6（敌人 + 地形）
敌人 Projectile: Layer=8 / Mask=1+4=5（玩家 + 地形，不会误伤敌人）
PickupItem: Layer=16 / Mask=4
InteractRay（Camera 下）: Mask=2+4+16=22，collide_with_areas = true
ExtractionZone: Layer=16 / Mask=1（Area 检测玩家）
GridMap（地图模板）: collision_layer=4 / collision_mask=4

5.2 关键节点分组（Groups）
player / weapon_controller / weapon_view / projectiles / lootable / loot_window /
raid_session / extraction_zone / skill_system / pause_menu / raid_result / recoil_component /
equipment / player_equipment（玩家装备栏） / enemy_spawn（刷新点 Marker3D） /
enemy_container（敌人父节点） / enemy（活着的敌人）

5.3 背包与武器槽
双数值模型：容积上限 + 负重上限（默认 20 / 30，见 player.tscn 的 Inventory 节点）。
武器槽：_slots: Array[ItemStack]，0/1 长枪（LONG），2 短枪（SHORT）。
换弹：按 WeaponData.caliber 通过 ContentRegistry.find_ammo_id_for_caliber() 找弹药 id，从背包扣除；填不满弹匣也允许，记录 loaded_ammo_id。
Inventory.remove_from_index(index, amount=-1)：按索引精确扣除（保留 weapon_state），供基地 UI 使用。

5.4 搜刮系统
敌人死亡不 queue_free()：碰撞层切到 16，加入 lootable 组，躺倒。
交互射线按 E 检测到 open_loot()，呼出双栏 UI（尸体 / 玩家背包，Shift 整组转移）。
尸体 UI 分两块：上部“装备栏”（武器/护甲/头盔/弹挂，逐件拿），下部“尸体上的物品”（carried_items + 随机掉落 + 弹药）。
拿装备前会 can_add 校验；拿不下会放回原槽，不会吞装备。

5.5 技能系统（熟能生巧模式）
SkillData（数据）+ SkillSystem（组件），挂在 Player 下。
经验接入点：
  搜刮物品：EventBus.skill_exp_gained.emit("looting", 10.0)
  开火：EventBus.skill_exp_gained.emit("shooting", 0.5)
  换弹完成：EventBus.skill_exp_gained.emit("reloading", 5.0)
  命中敌人：EventBus.enemy_hit -> +2
  击杀敌人：EventBus.enemy_killed -> +25（同时 GameState 记一次击杀）
玩家无独立经验条，总等级 = 所有技能等级之和。
持久化：SkillSystem.export_skills() -> Profile.skills；开局 _ready 时从 Profile 恢复。

5.6 存档机制
文件：user://profile_0.json / profile_1.json / profile_2.json（3 个手动栏位）
写盘时机：首次启动 / 基地出击前 / 退出 / 打开存档面板 / 手动保存 / 关窗口；Raid 进图备份、撤离提交、失败回滚
序列化字段：version / stash / equipped_weapons / backpack / equipment / skills / npc_affinity /
			  unlocked_maps / currency / death_drop_mode / stats
局内暂停菜单保存：先 GameState.sync_from_world() 再写档（见 9.3 已知限制）
序列化要点：
  - 只存 item_id，读档时通过 ContentRegistry 查回 ItemData
  - 新档 item_id 写完整 id（core:pistol_m9）；旧档短 id 通过别名解析
  - weapon_state 存 magazine_ammo / loaded_ammo_id / current_durability，loaded_ammo_id 也写完整 id
  - 背包/武器槽空位：装备槽存 null，其余容器存 {}
  - equipment 是 {slot_id: stack}，只存非空槽
  - stats 读档时统一转 int（旧档里可能是 0.0）

5.7 基地整备
界面：左仓库 / 中武器槽+服装护甲+背包 / 右地图+出击 / 顶栏等级统计与存读档 / 底部状态栏。
操作：
  单击仓库物品：
	- 武器 → 自动装进对应空闲槽（长枪 0→1，短枪只能 2）；槽位已满则替换，旧武器回仓库
	- 其他 → 整堆放进背包（Shift+单击只放 1 个），受容积/负重限制
  单击背包物品 → 整堆取回仓库（Shift+单击只取 1 个）
  单击已装备的武器槽 → 卸下回仓库
  服装/护甲槽：从仓库/背包拖入对应类型；单击卸下；拖回仓库
  拖拽：仓库/背包 → 武器槽/装备槽/另一个容器；槽位之间可互换；类型不匹配会拒绝并提示
  地图列表：按 MapData.min_level 排序；未解锁显示灰字并禁用
  出击校验：必须选中地图 + 至少装备一把武器 + 地图绑定了场景
装备/卸下/转移都不直接写盘，只标脏，避免把手动存到别的栏位的存档冲掉。

5.8 撤离闭环与结算
RaidSession：
  - _ready：若没有快照（直接 F6 跑地图）则自行 snapshot + 备份；时限优先取 GameState.current_map.raid_time_limit（灰盒图 600 秒）
  - 计时到 0 / 玩家死亡 / 放弃行动：finish_raid(false) + 原因文本
  - ExtractionZone 倒计时结束：_on_extracted() → finish_raid(true)
  - 结算后暂停游戏、显示鼠标、关闭暂停菜单、调用 RaidResultMenu.show_result()
ExtractionZone：
  - Layer=16 / Mask=1；停留时间优先取 MapData.extraction_hold_time（默认 5 秒）
  - 位于 main.tscn 的 (-28, 0, 0)，HUD 显示“撤离中… x / 5 秒”
RaidResultMenu：
  - 成功：绿色“撤离成功”，显示带出件数、估值、击杀、累计撤离
  - 失败：红色“行动失败”，说明物资已丢失、装备已回滚
  - 按钮：返回基地 / 退出游戏

5.9 HUD
顶部中央：Raid 倒计时（剩余 mm:ss，≤60 秒变红）
准星下方：撤离进度提示
左下：容积 / 负重条（文字与条分开）
其余：血量条、弹药、武器名、2D 武器序列帧、后坐力视觉

5.10 射击手感
5.10.1 子弹不继承玩家速度（v1.9 修正）
结论：子弹只按“开火瞬间准星方向 × 弹速” + 重力飞行，不叠加玩家左右移动速度。
  WeaponController.inherit_player_velocity = 0.0（默认）。实测玩家 vx=-4.95 时，子弹水平速度 |vx| = 0。
为什么以前看起来像惯性：玩家横移时相机也在平移，世界里的直线弹道投影到屏幕上会向移动反方向偏
  （4.16 m/s 横移、60 m/s 弹速约 54px），这是投影视差，不是速度继承。
  如果把这个值设成 1.0，才是真正把玩家速度叠进子弹（横移时子弹会带横向惯性），v1.9 起默认关闭。
调参（Player/WeaponController 的 Inspector）：
  0.0  默认/推荐：只按准星方向 + 重力，子弹不随玩家横移
  0.3~0.5  折中（仅特殊手感需求）
  1.0  完整叠加玩家水平速度（会出现横向惯性/提前量，不推荐常规射击）

5.10.2 2D 武器摆动（WeaponSway）
节点：HUD/WeaponView/WeaponSway（scripts/entities/weapon_sway.gd），控制 WeaponSprite 的 position/rotation。
只影响表现，不影响子弹方向与命中。
参数（Inspector）：
  目标 target_path = ../WeaponSprite；总开关 sway_enabled
  移动摆动：bob_amount (8,5) / bob_frequency 10 / bob_speed_reference 5 / bob_smoothing 8
  视角晃动：look_sway_amount (0.45,0.35) / look_sway_max (26,18) / look_sway_smoothing 9 / look_sway_rotation_deg 1.5
  待机呼吸：idle_amount 2 / idle_frequency 1.5
  视觉后坐：recoil_recovery 12 / recoil_rotation_amount 0.12
调参：走路太晃降 bob_amount.y；转视角拖太远降 look_sway_amount/max；想稳重降 rotation、升 smoothing。

5.10.3 后坐力（数据在武器 .tres 的“后坐力”分组）
相机后坐：Player/RecoilComponent；开火时立刻抬 Head 俯仰 + 随机左右偏转，然后指数回正。
视觉后坐：WeaponSway.add_recoil_kick()，枪上顶 + 随机倾斜。
触发顺序：WeaponController._apply_recoil() 在子弹生成之后调用（本发按开火前准星，后坐影响下一发）。
参数（WeaponData）：recoil_pitch / recoil_yaw / recoil_max_pitch / recoil_recovery / recoil_view_kick
当前值：
  手枪 2.4 / 0.55 / 7 / 12 / 9
  步枪 1.5 / 0.5 / 14 / 5 / 5
连射平衡上抬 ≈ 射速 × recoil_pitch ÷ recoil_recovery。
RecoilComponent 使用 ±88° 限制（player.gd 是 ±89°），只记录实际应用的旋转，避免回正漂移。

5.11 GridMap 地图工具（v1.8）
GridMap 是 Godot 内置节点；项目装了本地编辑器插件 addons/gridmap_tools，用来把“调色板场景”生成 MeshLibrary。
- 面板：编辑器右侧“GridMap 地图工具”，① 生成 MeshLibrary，② 打开地图模板
- 调色板：scenes/map_kit/space_station_palette.tscn（floor/wall/wall_low/pillar/crate/ceiling/lamp）
- MeshLibrary：data/gridmap/space_station_meshlib.tres
- 模板：scenes/map_kit/gridmap_template.tscn（cell_size=2m，GridMap collision_layer=4）
- 命令行：Godot --headless --path <项目> --script res://tools/build_gridmap_meshlib.gd
完整操作见 docs/地图制作指南.md。
注意：重新生成 MeshLibrary 只追加、不改顺序，否则已画地图图块 id 会错位。

5.12 装备栏系统（v1.8）
目标：数据驱动装备栏，当前放武器/护甲/头盔/弹挂，未来加服装只加数据；玩家和人形敌人共用。
数据层：
  EquipmentSlotData：id / display_name / kind（WEAPON_LONG / WEAPON_SIDEARM / GEAR / CYBERWARE）/ gear_slot / order
  EquipmentLayoutData：槽位列表（player_layout.tres / humanoid_layout.tres）
  GearData：gear_slot / armor_value / armor_profile / covered_slots / extra_capacity
  EquipmentRules：基地字典与 EquipmentComponent 共用的槽位/覆盖规则
组件：EquipmentComponent（scripts/raid/equipment_component.gd）
  slots: {slot_id: ItemStack}；equip / unequip / can_accept / find_empty_slot_for /
  get_weapon_stack / get_slot_stack / get_armor_for_part / is_slot_blocked /
  to_dict / load_from_dict；信号 slot_changed / equipment_changed
  load_from_profile=true 时从 GameState.profile.equipment 载入（玩家）
玩家：
  Player/EquipmentComponent 使用 player_layout.tres，管理头/身体/手/腿/弹挂
  武器仍在 WeaponController 的 4 个槽位（Profile.equipped_weapons），装备栏 UI 同时展示两者
  Profile.equipment 随存档保存；GameState.sync_from_world() 把局内装备栏写回
  护甲值由 HealthComponent 按部位读取（见 5.22 / 5.52）
基地 UI：4 个武器槽（0/1 长枪、2 手枪、3 近战）+ 五个数据驱动槽（头/身体/手/腿/弹挂）
敌人：enemy.tscn 自带 EquipmentComponent + HealthComponent；EnemyData 用
  primary_weapon/sidearm/armor_item/helmet_item/hands_item/legs_item/rig_item 配置；
  死亡后装备栏保留，搜刮 UI 可逐件拿走
新增装备：data/items 新建 GearData .tres 填 gear_slot；新槽位在布局 .tres 加 EquipmentSlotData；不用改代码

5.13 敌人类型与状态机（v1.8，v1.11 扩展）
两种敌人（同一个 enemy.tscn，靠 EnemyData 区分）：
  melee_scav.tres：紫色胶囊，近战，35 血，追到 1.7m 内按 1.1s 间隔造成 10 伤害
  ranged_scav_rifle.tres：黄色胶囊，步枪，45 血，保持 9m 左右，用 rifle_ak 射击
  ranged_scav_pistol.tres：黄色胶囊，手枪，35 血，保持 6.5m 左右，用 pistol_m9 射击
EnemyData 关键字段：
  behavior（0 近战 / 1 远程）、max_health、move_speed、tint_color、sight_range、
  sight_angle_deg / hearing_range / search_duration / patrol_wait、
  attack_range / attack_interval / attack_damage、preferred_range / retreat_range /
  fire_interval / accuracy_spread_deg / aim_height、
  equipment_layout / primary_weapon / sidearm / armor_item / helmet_item / rig_item、
  carried_items / ammo_drop_id / ammo_drop_count / loot_table
状态机：
  EnemyStateMachine + 状态脚本 scripts/entities/enemy_states/
  idle → 看到/听到 → chase；有巡逻点 → patrol
  patrol → 在 enemy_patrol 点之间巡逻；看到/听到 → chase
  chase → 近战进入 attack_melee；远程进入 attack_ranged；丢失目标 → search
  search → 去最后已知位置，到达后搜索；超时 → patrol
  attack_melee / attack_ranged → 丢失视野 → search / patrol
  任意 → dead（_die() 里切换，尸体逻辑不变）
  Enemy 提供接口：has_target_in_sight / get_distance_to_player / move_towards_player /
  move_away_from_player / move_to_position / move_to_last_known / stop_moving / face_player /
  try_melee_attack / try_ranged_attack
远程射击：
  - 使用装备栏里的武器（WeaponData + WeaponState），消耗弹匣、打空按 reload_time 换弹
  - 伤害/弹速/重力来自 loaded_ammo_id 对应的 AmmoData
  - 子弹从敌人胸口生成，带 accuracy_spread_deg 散布；敌人子弹 mask=5，玩家子弹 mask=6
  - AI 开火节奏用 EnemyData.fire_interval 控制（不直接用武器 fire_rate）
搜刮：尸体携带 carried_items + 装备栏；装备先 can_add 再 take，武器保留剩余弹匣
新增敌人：复制 data/enemies/*.tres 改数值/装备/颜色；新行为才加状态脚本

5.14 动态刷怪（v1.9）
地图不再固定摆敌人，由 RaidSession 按 MapData + 场景刷新点生成：
  - 场景里放 Marker3D，加入 enemy_spawn 组（main.tscn 已有 Spawn01~09）
  - 敌人统一挂到 enemy_container 组下（main.tscn 的 Enemies）
  - MapData.enemy_count_range：本次刷几个（灰盒图 3~5）
  - MapData.enemy_roster：敌人池（Array[EnemyData]；旧字段）
  - MapData.enemy_roster_ids：敌人 id 池（Array[String]，如 core:melee_scav；优先使用）
  - RaidSession 用 ContentRegistry.get_enemy(id) 解析；解析不到会警告并回退旧 roster
  - MapData.enemy_scene：敌人场景（默认 enemy.tscn）
  - MapData.min_spawn_distance：刷新点离玩家至少多远（默认 12m）
  - 可用刷新点不足时按实际数量刷；直接 F6 没有 MapData 时用默认池（2~4 个）
加新地图刷新点：场景放 Marker3D → 加 enemy_spawn 组；数量/敌人池写在 MapData。
注意：动态刷怪与手动摆敌人二选一，否则会叠加。

5.15 掉落表（v1.9）
数据：
  LootEntryData：item、weight、min_count / max_count
  LootTableData：min_rolls / max_rolls、entries、guaranteed
  文件：data/loot/loot_scav_common.tres、loot_scav_rifle.tres、loot_scav_pistol.tres
结算：LootService.roll(table) -> Array[ItemStack]
  - 先结算 guaranteed，再随机抽 min_rolls~max_rolls 条（按权重），每条随机数量
  - 可堆叠物品自动合并；武器生成满弹匣 WeaponState
  - Enemy._die() 调用 roll，结果追加到 carried_items（与装备栏、ammo_drop 一起显示在搜刮界面）
加新表：新建 LootTableData → data/loot；entries 加 LootEntryData；拖到 EnemyData.loot_table。
“必掉”条目放 guaranteed。

5.16 武器动画与换弹同步（v1.9）
文件：scripts/entities/weapon_view.gd
约定：SpriteFrames 必须有 idle / fire / reload 三个动画名。
  - fire：每次开火都 stop → frame=0 → play("fire")，上一枪没播完也从头重播
  - reload：播放速度 = 动画总时长 / WeaponData.reload_time，clamp 到 0.2~5.0
	（动画总时长 = frame_count / animation_speed）
  - idle：切枪/动画播完自动回 idle，并把 speed_scale 重置为 1
  - 换弹结束点由 WeaponController 的 reload_time 决定，动画只是跟着时间走
调参：改 WeaponData.reload_time 即可让动画自动适配；改 SpriteFrames 的 FPS/帧数会改变动画总时长。

5.17 主菜单与启动流程（v1.10）
启动场景：scenes/ui/main_menu.tscn
  - 开始游戏：读取 0 号档（没有就使用 GameState 启动时创建的默认档）→ Base
  - 载入游戏：复用 SaveLoadPanel，选 0~2 号档 → 设置 GameState.profile / active_save_slot → Base
  - 设置：复用 SettingsMenu（音量/灵敏度/全屏）
  - 退出游戏：get_tree().quit()
Base 右上角“主菜单”：先 _flush_save() 再回到 MainMenu（不会丢整备结果）
Base 的“出击”：进入 MapData.scene，随后 RaidSession 接管计时/刷怪/结算
结算“返回基地”：回 Base；Base 再次“主菜单”才回主菜单
BGM：MainMenu → menu；Base → base；RaidSession → raid

5.18 场景复用与地图模板（v1.10）
从 main.tscn 抽出的可复用场景：
  - scenes/ui/hud.tscn：HUD（血量/弹药/倒计时/武器视图/音量条），所有地图共用
  - scenes/ui/raid_ui.tscn：HUD + 暂停菜单 + 结算 + 背包 + 搜刮 + F1 + GameManager
  - main.tscn 现在只保留：世界环境/灯光/Map/Player/Enemies+刷新点/Projectiles/RaidUI/RaidSession/ExtractionZone
地图模板：scenes/maps/map_template.tscn
  - 内含光照、临时地板、Player、4 个 enemy_spawn 刷新点、Projectiles、RaidUI、RaidSession、ExtractionZone
  - 新地图做法：复制模板 → 改名 → 替换 Map 下的地形（GridMap/模型）→ 移动 Player/刷新点/撤离点 → 保存
  - 然后在 data/maps 新建 MapData 指向新场景，填 enemy_count_range / enemy_roster / 时限
  - 详细步骤见 docs/地图制作指南.md
不要在每个地图里复制 HUD/暂停/结算 UI；改 scenes/ui/* 会全局生效。

5.19 BGM 与设置（v1.10）
BGM：
  - MusicManager（Autoload）扫描 data/music/*.tres（MusicTrackData），按 id 播放
  - 两路 AudioStreamPlayer 交叉淡化；暂停游戏时继续播放
  - 音频总线：Music（BGM）/ SFX（音效）/ Master；设置里的音乐音量直接改 Music 总线
  - 曲目：menu/base/raid；WAV 由 MusicManager 设置无缝循环，OGG 需在导入设置勾 Loop
  - 新增/替换 BGM 见 docs/如何添加BGM.md
设置菜单修复：
  - Dim 改为全屏遮罩（之前只有 40×40，点击会穿透）
  - 音量滑条 0~100%（之前 0.1~3.0，超过 1 被 clamp），并显示百分比
  - 灵敏度显示 ×倍数；打开面板时从 Settings 重新拉取数值（set_value_no_signal，避免打开就写盘）
  - 所有改动通过 Settings 立即应用到总线/窗口，并自动保存到 user://settings.cfg
  - 设置入口：主菜单、基地顶栏、暂停菜单

5.20 AI 感知 / 巡逻 / 搜索 / 导航（v1.11）
感知组件：Enemy/Perception（scripts/entities/enemy_perception.gd）
  - 视锥：EnemyData.sight_angle_deg（总角度），超出角度看不到；距离 <2.5m 时忽略视锥
  - 遮挡：从敌人眼睛（eye_height 1.5）到玩家胸口（+1.0）打一条世界层（4）射线，命中墙就看不到
  - 距离：EnemyData.sight_range
听觉：
  - EventBus.noise_emitted(position, radius, kind)
  - 玩家开枪：WeaponController 在开火后发 radius=35 的 "gunshot"
  - 玩家跑动：Player 每 0.45 秒发 radius=8 的 "footstep"（速度 >1 且在地面）
  - 敌人只接受 min(radius, EnemyData.hearing_range) 内的声音；听到后记住声源位置并去调查
  - 注意：听觉记住的是“声源位置”，不是玩家的实时位置；到现场后要重新用视觉找
EnemyData 新增字段：
  sight_angle_deg（默认 110）、hearing_range（24）、search_duration（5）、patrol_wait（2）
状态机（scripts/entities/enemy_states/）：
  idle     → 看到/听到 → chase；有巡逻点 → patrol
  patrol   → 在 enemy_patrol 点之间走，每点停 patrol_wait；看到/听到 → chase
  chase    → 看得见就追；丢失后去最后已知位置，到达 → search
  search   → 前往最后已知位置；到达后原地转头 search_duration 秒；看到 → chase；超时 → patrol
  attack_melee / attack_ranged → 丢失视野 → search（有最后已知）或 patrol
导航：
  - 敌人挂 NavigationAgent3D；地图里放 NavigationRegion3D
  - scripts/map/nav_region.gd 在运行时生成一块矩形 NavigationMesh（模板 36×36，灰盒 104×18）
  - 没有导航网格时 move_to_position 会退回直线移动
  - 正式 GridMap 地图建议在编辑器里 Bake NavigationMesh，不要用矩形盖住墙；详见 docs/地图制作指南.md
巡逻点：刷怪 Marker3D 同时加入 enemy_spawn 与 enemy_patrol 组；也可单独放只属于 enemy_patrol 的 Marker3D。

5.21 经济 / NPC 商人 / 撤离津贴（v1.11，v1.12 NPC 化）
资金：Profile.currency（随存档保存），基地顶栏“资金 ¥N”
撤离津贴（GameState.finish_raid(true)）：
  津贴 = extraction_base_reward + floor(带出物总估值 × extraction_bonus_ratio)
  默认 50 + 10%；东西仍然带回，可以回基地卖；失败不发津贴
  成功撤离还会给所有 NPC 加好感度（NpcData.affinity_per_extraction）
NPC 商人（基地顶栏“商人”）：
  - 军需官 quartermaster：武器/弹药/装备；医疗官 medic：医疗/药品
  - 每个 NPC 独立货架（NpcData.shop_entries）、独立好感度、独立买卖比例
  - 商品可配置 min_affinity / required_map_id / price_multiplier / unlock_hint
  - 交易 +好感度；好感度/地图条件满足才能买
  - 买武器生成满弹匣 WeaponState；可堆叠物品自动合并；收购按 buy_types 过滤
  - 买卖只改 Profile，基地标记“有未保存改动”，出击/退出/手动保存时落盘
配置：
  - data/economy/economy.tres（全局撤离津贴/最低价/旧兜底比例）
  - data/npcs/*.tres + data/npcs/entries/*.tres（NPC 货架与价格）
详细说明见 docs/经济与商店.md、docs/NPC商人与好感度.md。

5.22 生命 / 护甲 / 部位（v1.11，v1.32 已被完整版替代）
v1.11 的简化版：
  - HealthComponent 管 current_health / max_health；Player.take_damage 委托
  - 护甲值 = 全部 GearData.armor_value 之和；减伤 armor/(armor+50)，上限 75%
  - 命中点 y 判定头 2.0× / 腿 0.75×
v1.32 已升级为 7 部位塔科夫式生命 + 按部位护甲 + 身体装备覆盖；
完整说明见 5.52 与 docs/部位生命与装备覆盖.md。敌人也已挂 HealthComponent。

5.23 Tab 装备 + 背包（v1.11）
scenes/ui/inventory_panel.tscn / scripts/ui/inventory_panel.gd：
  - 上半部分：4 个武器槽（0/1 长枪、2 手枪、3 近战）+ 服装/护甲槽（GearSlotView，按玩家 EquipmentLayoutData 动态生成）
  - 下半部分：背包 ItemList + 容积/负重
  - 双击背包里的武器：调用 WeaponController.equip_from_backpack()，然后从背包移除
  - 打开时暂停游戏、显示鼠标；Tab 关闭、恢复捕获
  - 武器槽/护甲槽在局内支持拖拽装备/卸下；商店/搜刮仍以点击为主

5.24 NPC 商人与好感度（v1.12）
入口：基地顶栏“商人” → MerchantPanel
两个 NPC：
  quartermaster（军需官 · 铁砧，order 0）：手枪/9mm/AK-47/7.62/头盔/弹挂/防弹衣
  medic（医疗官 · 白鸦，order 1）：绷带/医疗包/急救针
数据：
  NpcData（data/npcs/*.tres）：id、order、display_name、title、description、portrait、accent_color、
    shop_entries: Array[NpcShopEntryData]、buy_ratio、sell_ratio、buy_types、
    max_affinity、affinity_per_trade、affinity_per_extraction
  NpcShopEntryData（data/npcs/entries/*.tres）：item、price_multiplier、min_affinity、
    required_map_id、unlock_hint
  NpcDatabase（Autoload）：启动扫描 data/npcs/**，只注册 NpcData；提供 all_npcs/get_npc
好感度：
  - Profile.npc_affinity = {npc_id: int}，旧档缺失自动 {}
  - 每笔交易 +affinity_per_trade；成功撤离 +affinity_per_extraction；上限 max_affinity
  - 商品按 min_affinity / required_map_id 解锁；锁定显示原因
立绘：
  - NpcData.portrait 为空时显示“立绘占位”
  - 美术资源到位后把 Texture 拖到 portrait 字段即可，UI 自动切换
价格：
  买价 = ceil(base_value × NpcData.buy_ratio × entry.price_multiplier)
  卖价 = floor(base_value × NpcData.sell_ratio)
  收购过滤 = NpcData.buy_types（军需官 [4,1,5]，医疗官 [2]）
新增 NPC / 商品：
  1. data/npcs/entries 新建 NpcShopEntryData
  2. data/npcs 新建 NpcData，shop_entries 拖入条目
  3. 设置 order/portrait/买卖比例/好感度参数
  4. 重启游戏，NpcDatabase 自动加载，不需要改代码
医疗物品：
  bandage（绷带）、stim_pack（急救针）已加入物品与医疗官货架；v1.15 起为 ConsumableData，
  局内右键“使用”调用 HealthComponent.heal()
详细说明见 docs/NPC商人与好感度.md。

5.25 ContentRegistry / 命名空间（P10-A，v1.13）
目的：给物品加命名空间，为 Mod 做准备；旧档/旧代码保持可用。
核心规则：
  - .tres 里的 id 仍写短 id（pistol_m9）；注册时完整 id = "core:" + id
  - 短 id 作为别名；旧存档短 item_id 可读
  - 新存档 item_id / loaded_ammo_id 写完整 id（core:pistol_m9）
  - 完整 id 重复：拒绝注册并警告
  - 短 id 重复：别名变歧义，get_item(短 id) 返回 null，必须用完整 id
API（Autoload ContentRegistry）：
  register_item(item, p_namespace="core")、register_alias(alias, full_id)
  canonical_id(id) / canonical_id_for_item(item)
  get_item(id) / has_item(id) / all_ids() / get_all_items()
  find_ammo_id_for_caliber(caliber) -> 短 id（换弹匹配背包用）
  namespace_of(id) / base_id_of(id)
其它内容（P10-B）：
  register_content(kind, resource, base_id, p_namespace="core")；kind = enemies/maps/npcs/loot/equipment
  get_content / canonical_content_id / content_count
  get_map / all_maps / get_enemy / all_enemies / get_npc / all_npcs /
  get_loot_table / all_loot_tables / get_equipment_layout / all_equipment_layouts
  - 基地地图列表来自 ContentRegistry.all_maps()，不再直接扫 data/maps
  - NpcDatabase 是 ContentRegistry 的 NPC 兼容门面
  - MapData.enemy_roster_ids 由 RaidSession 通过 ContentRegistry.get_enemy() 解析
兼容：
  - ItemDatabase 变成 ContentRegistry 的薄门面，旧调用 ItemDatabase.get_item("pistol_m9") 不变
  - 存档新读旧可以；旧版本游戏读新存档会不认识 core: 前缀（单向兼容）
  - 未知 item_id 仍然丢弃该堆并警告；P10-B/占位物会改进
Autoload：ContentRegistry 在 ItemDatabase 之前、SaveSystem 之后。
详细说明见 docs/ContentRegistry 与命名空间.md。

5.26 物品右键菜单与详情（v1.15）
ItemUI（Autoload）：
  - 右键菜单动作：equip（立即装备）/ unequip（卸下装备）/ view（查看）/ use（使用）/ drop（丢弃）
  - open_context(stack, actions, callback)；view 由 ItemUI 自己打开详情
  - show_info(stack) 打开详情面板；close_all()
  - 菜单是 PopupMenu，process_mode=ALWAYS，暂停时也能用
覆盖范围：
  - 基地：仓库/背包物品行、3 武器槽、服装/护甲槽
  - 局内 Tab：背包列表、武器槽、护甲槽
  - 搜刮界面/商人商品行：右键查看
动作：
  - 立即装备：武器找 0/1/2 槽；服装/护甲找接受 gear_slot 的槽；旧装备回仓库/背包
  - 卸下装备：基地回仓库；局内回背包（放不下则保持装备）
  - 使用：只有 ConsumableData 且只在局内背包出现
  - 丢弃：基地直接删除；局内从背包/装备槽移除并生成灰盒 PickupItem
详情面板（scenes/ui/item_info_panel.tscn）：
  - 通用：体积/重量/价值/堆叠上限/描述
  - 武器：类型/口径/弹匣/当前弹匣/耐久/射速/换弹/射击模式/散布/弹丸/伤害/弹速/后坐力
  - 弹药：口径/伤害/弹速/重力
  - 装备：槽位/护甲值/额外容量
  - 消耗品：回血/使用时间/使用说明
  - 所有数值从 .tres 读取，不在 UI 里硬编码
丢弃灰盒：
  - PickupItem 统一灰色方块；动态加 Label3D 显示“物品名 ×数量”
  - 位置在玩家前方约 0.9m；E 可拾取；后续替换为 2D 美术
  - 基地是纯 UI，丢弃直接删除

5.27 消耗品与医疗效果（v1.15）
ConsumableData（extends ItemData）：heal_amount、use_time、use_text
当前医疗品：
  bandage（绷带）heal 20
  medkit（医疗包）heal 50
  stim_pack（急救针）heal 80
使用流程（局内 Tab 背包右键 → 使用）：
  - 生命已满：提示，不消耗
  - HealthComponent.heal(heal_amount)
  - 数量 -1；为 0 移除；刷新背包/容量
  - use_time 目前只展示，实际立即生效
基地不提供“使用”（基地没有玩家生命值）。
新增消耗品：data/items 新建 ConsumableData，item_type=MEDICAL，填 heal_amount；右键“使用”自动出现；
上架/掉落照常配 NpcShopEntryData / LootTable。
详细说明见 docs/物品右键菜单与消耗品.md。

5.28 武器数据 / 改装接口 / 敌人枪声（v1.16）
WeaponData 新增：
  ergonomics（0~100 人机功效）
  modding_enabled（整把武器是否开放改装）
  mod_slots: Array[WeaponModSlotData]（每个接口独立开关）
WeaponModSlotData：
  id / display_name / enabled / allowed_tags / description
  - 只有 modding_enabled=true 且 slot.enabled=true 的接口才算开放
  - allowed_tags 留给未来附件筛选
WeaponData 方法：is_modding_available / get_enabled_mod_slots / has_mod_slot
当前配置：
  手枪 ergonomics 78，开放枪口；弹匣/瞄具锁定
  AK-47 ergonomics 45，开放枪口/瞄具/握把；弹匣/枪托锁定
人机功效效果：
  - RecoilComponent：ergonomics 越高，后坐 pitch/yaw 越小、回正越快
  - WeaponSway.set_ergonomics：ergonomics 越高，move bob / look sway 越小
  - 重量目前只参与背包负重和详情，不影响移速（后续可加）
武器模板：data/templates/weapon_template.tres（不在 ContentRegistry 扫描目录，不会变成物品）
  复制到 data/weapons 后改 id/数值/动画/音效即可
敌人枪声：
  - 玩家：WeaponController/ShootPlayer（AudioStreamPlayer）
  - 敌人：Enemy/ShootSound（AudioStreamPlayer3D）
  - 两者都读同一个 WeaponData.shoot_sound；敌人是 3D 定位+距离衰减
  - 敌人开火时 _play_shoot_sound(wd) 设置 stream 并 play
改装系统现状：
  - 只做数据接口 + 物品详情展示
  - 还没有附件物品、安装/拆卸 UI、属性加成；后续做改装系统直接读字段
详细说明见 docs/武器数据与改装接口.md。

5.29 音效替换 / 子弹呼啸（v1.17）
已下载并接入（全部 CC0）：
  pistol_shot.mp3 / rifle_shot.mp3          手枪/步枪枪声
  reload_pistol.wav / reload_rifle.wav      换弹
  bolt_action.mp3                          拉栓
  bullet_whiz.mp3                          子弹呼啸
  shell_drop.mp3                           弹壳落地
WeaponData：
  reload_sound：换弹开始时由 WeaponController/ReloadPlayer 播放
  bolt_sound + bolt_action：栓动武器开火后 0.28s 由 BoltPlayer 播放
  shoot_sound：玩家 ShootPlayer 和敌人 ShootSound（3D）共用
AmmoData：
  whiz_sound：敌人子弹在玩家 3m 内经过时，Projectile/WhizSound 播放；玩家自己的子弹不播
玩家节点：
  WeaponController/ShootPlayer、ShellDropPlayer、ReloadPlayer、BoltPlayer
敌人节点：
  Enemy/ShootSound（AudioStreamPlayer3D，100m 衰减）
- 旧 shoot.wav / shell_drop.wav 已删除；所有引用改到新文件
- 音效是 Freesound HQ MP3 preview / OGA WAV；来源、作者、许可见 docs/音效来源与许可.md
- 拉栓音效已接入数据，但当前手枪/AK 不是栓动武器（bolt_action=false）；以后做栓动枪时打开即可
详细说明见 docs/音效来源与许可.md。

5.30 武器标签 / 标签技能（v1.18，v1.20 起标签由 AttachmentService 按 WeaponState 计算）
标签 id = 技能 id，全部在 data/skills/<tag>.tres：
  pistol 手枪 / revolver 左轮 / machine_pistol 冲锋手枪 / smg 冲锋枪
  carbine 卡宾枪 / semi_auto_rifle 半自动步枪 / automatic_rifle 自动步枪
  bolt_action_rifle 栓动步枪 / dmr 精确射手步枪 / sniper_rifle 狙击步枪
  shotgun 霰弹枪 / lmg 轻机枪
WeaponData：
  tags：武器本身标签（经验 ×1.0）
  mod_tag_exp_multiplier：改装标签经验系数，默认 0.6
  skill_exp_per_shot：每发基础经验，默认 0.5
有效标签（基础 + 已装配件 granted_tags）：
  AttachmentService.get_effective_tags(data, state)
  AttachmentService.get_tag_exp_multiplier(data, state, tag)
  AttachmentService.is_mod_tag(data, state, tag)
示例（手枪）：
  基础 tags=["pistol"]
  装 pistol_stock（stock，granted_tags=["carbine"]）→ 追加 carbine
  再装 pistol_full_auto（fire_control，granted_tags=["smg"]）→ 再追加 smg
  每发经验：pistol +0.5、carbine +0.3、smg +0.3
技能：
  ContentRegistry 扫描 data/skills/（skill 命名空间），SkillSystem 从它注册
  开火时 WeaponController 遍历 get_effective_tags()，调用 add_weapon_tag_exp(tag, 0.5, 系数)
  技能等级/经验存 Profile；加成效果暂未实现
  总等级 = 所有技能等级之和；加入标签技能后总等级会变大
改装/配件安装见 5.32；标签/技能详细说明见 docs/武器标签、技能与换弹动画.md。

5.31 多套换弹动画（v1.18）
动画命名规范：
  reload_empty      空仓换弹（带拉枪机/上膛）
  reload_tactical   战术换弹（未空仓，不拉枪机）
  reload_stage_1    两段式第一段（退壳/取弹）
  reload_stage_2    两段式第二段（装填/上膛）
  reload            旧通用动画 / fallback
选择：
  普通武器：弹匣 0 → reload_empty；未空仓 → reload_tactical；缺失回退 reload
  两段式（two_stage_reload=true）：
    第一段时长 = reload_time * reload_stage_split（默认 0.45）
    第二段 = 剩余时长
切枪保留：
  WeaponState.reload_stage（1/2）+ reload_stage_remaining
  第一段或第二段中途切走 → 阶段和剩余时间保留
  切回来 → 继续当前阶段；两段完成 → 清空阶段、更新弹匣、加换弹经验
素材：
  pistol_frames.tres / rifle_frames.tres 已复制 4 个变体（目前都是原 reload 的复制）
  新素材到了直接在 SpriteFrames 替换；缺变体运行时回退 reload，批量补变体用 tools/add_reload_variants.gd
  弹匣在换弹开始时已补上；逐发装填/退壳逻辑以后再做
详细说明见 docs/武器标签、技能与换弹动画.md。

5.32 配件系统（v1.20）
AttachmentData（extends ItemData，item_type=ATTACHMENT）：
  slot_id / granted_tags / weapon_overlay
  ergonomics_delta / recoil_pitch_mult / recoil_yaw_mult / recoil_recovery_mult
  weight_delta / magazine_ammo_bonus / fire_rate_mult
注册：ContentRegistry 扫描 data/attachments/，Mod 可外部添加；配件是物品（可买卖/掉落）。
安装状态：WeaponState.installed_attachments（每把枪独立，随存档）。
AttachmentService（静态）：
  get_attachment / all_attachments / attachments_for_slot
  get_installed / get_installed_in_slot / can_install / install / uninstall
  get_effective_tags / get_tag_exp_multiplier / is_mod_tag
  get_effective_ergonomics / recoil / fire_rate / mag_capacity / weight
改装 UI：局内右键武器槽 → 改装 → WeaponModPanel；安装从背包消耗，卸载退回。
属性接入：人机功效、后坐倍率、射速倍率、弹匣容量已生效；weight_delta 暂只展示。
美术：icon（背包/详情）、weapon_overlay（WeaponView.set_attachment_overlay 覆盖层）。
详细说明见 docs/配件系统与改装.md。

5.33 局内界面开关（v1.21）
UiState（Autoload）统一处理 Raid 内的界面栈：
  - push(panel) / remove(panel)：背包、调试、搜刮、改装、物品详情、暂停菜单都注册
  - 栈非空：get_tree().paused = true，鼠标可见；栈空：恢复游戏并捕获鼠标
  - Esc：关闭最上层；没有界面时开关暂停菜单
  - Tab：开关背包（再次 Tab 或 Esc 关闭）
  - F1：开关调试面板（再次 F1 或 Esc 关闭）
  - 暂停菜单打开时，Tab/F1 不会叠在它上面
  - 结算时 UiState.force_close_all() 关闭所有叠层，避免界面压在结算下面
各面板只负责 open()/close() 与内容，不再自己抢 Esc/改 paused：
  InventoryPanel / DebugPanel / LootWindow / WeaponModPanel / ItemInfoPanel / PauseMenu
基地（base.tscn）不走 UiState；仍由 base_screen 处理 Esc（商人/存档/设置）。
已知：暂停菜单里的存档/设置子面板，Esc 会关掉整个暂停菜单（不会只退子面板）。

5.34 空库存出击与测试补给（v1.22）
出击：base_screen._on_launch_pressed 不再要求“至少装备一把武器”；空库存也能进图。
  - 未装备武器只打印 warning，不阻止出击
  - 进图后 WeaponController 没有武器时，玩家可以在地面拾取/搜刮
main.tscn 新增 GroundLoot（scripts/raid/ground_loot_spawner.gd）：
  - 出生点前方 (2,0.6,-2) 一把 pistol_m9（满弹匣）
  - 附近 (2.8,0.6,-2.6) 60 发 9mm
  - 只在灰盒测试图；正式地图可复制节点改 weapon_id/ammo_id/数量/偏移
存档备份：SaveSystem.save 写盘前把旧档复制为 profile_N.json.bak，误覆盖/坏档可手动恢复。

5.35 敌人掉落（v1.22）
子弹：EnemyData.ammo_drop_count 决定数量；口径自动取 primary_weapon（没有则 sidearm）的 caliber。
  - ammo_drop_id 已弃用，不再参与掉落
战利品表：data/loot/*.tres，min_rolls/max_rolls 决定抽几次，entries 按权重；当前 0~1 抽。
  - 已从三张表移除子弹，避免和武器口径不一致
装备：武器必掉；护甲/头盔/弹挂按 EnemyData.equipment_drop_chance（默认 0.35）概率保留。
当前数值：近战子弹 0；手枪 8 发 9mm；步枪 12 发 7.62。
详细调法见 docs/敌人掉落与调整.md。

5.36 搜刮修复 / 音乐播放器 / 战斗音乐（v1.23）
搜刮：
  - LootWindow 改为 PROCESS_MODE_ALWAYS：暂停时按钮仍可点
  - 新增 close() 转发 close_loot()，UiState 的 Esc 能正确关窗并清状态
音乐播放器：
  - MusicPlayerPanel：列出 data/music 曲目，显示 stream.resource_path 的文件名
  - 主菜单 / 基地 / 局内暂停菜单各有「音乐」按钮
  - 局内注册 UiState，Esc 关闭
战斗音乐：
  - MusicTrackData.combat_stream（可选）+ combat_volume_db/combat_fade_in/combat_fade_out
  - MusicManager：默认层 + 战斗层两个 AudioStreamPlayer 同时播放；战斗层默认 -60dB
  - 进入战斗：默认层淡出、战斗层淡入；脱战反向
  - 没有 combat_stream 的曲目不启用战斗层；是否有战斗版在曲目开始时判定一次
  - CombatDirector（Autoload）每 0.2s 检查敌人 is_in_combat()（chase/attack/search）
    变化时发 EventBus.combat_state_changed(active)
  - MoonlightIII 已配置 combat_stream（moonlight3loop_battle.wav），默认/战斗版两首
详细说明见 docs/音乐播放器与战斗音乐.md。

5.37 音乐分组 / 关卡音乐开关（v1.24）
MusicTrackData：
  scene_group：DEFAULT（主菜单/基地） / LEVEL（关卡）
  priority：LEVEL 组多首时，进入关卡选 priority 最高的
当前：
  menu_theme / base_theme -> DEFAULT
  MoonlightIII -> LEVEL，priority 10
  MoonlightIII.combat_stream = moonlight3loop_battle.wav
MusicManager.play_level_music()：挑 LEVEL 组 priority 最高的曲目播放
Settings.level_music_enabled：默认 true
  - 开启：进入 Raid 切换关卡音乐
  - 关闭：进入 Raid 不调用 play，继续播放进入前的曲目
设置菜单：新增「关卡音乐 → 进入关卡时切换」CheckBox，持久化到 settings.cfg
音乐播放器照常列出全部曲目；手动选曲不受关卡开关限制。

5.38 物品拖拽（v1.24）
局内 Tab：
  - InventoryItemList（背包列表）作为拖拽源
  - WeaponSlot / GearSlotView 同时是拖拽源和目标
  - 拖到对应武器/护甲槽 -> 装备
  - 拖回背包 -> 卸下
  - 拖到面板外 -> ItemDragCatcher 触发丢弃，生成 PickupItem
  - 拖到错误槽位 -> _can_drop_data 返回 false，拖拽取消，不会误丢
  - 面板外的判定：ItemDragCatcher 检查鼠标是否在 Panel 的 global_rect 内
基地：
  - 原有 BaseItemRow / ItemDropZone / GearSlotView 拖拽保留
  - WeaponSlot 新增拖拽源，可拖回仓库/背包
详细说明见 docs/物品拖拽.md。

5.39 F1 刷怪 / 地图解锁（v1.24）
F1 DebugPanel 新增「刷新敌人」按钮：
  - 清空 enemy_container 下的敌人与尸体
  - CombatDirector.reset()
  - RaidSession._spawn_enemies() 重新刷怪
地图解锁：
  - _is_map_unlocked 只看 _total_level() >= map.min_level
  - unlocked_maps 保留为旧档兼容字段，不再作为硬白名单
  - map_1.tres（min_level 1）现在可以在任意等级进入
  - ContentRegistry.all_maps 排序改为 min_level + id，灰盒图默认排第一

5.40 主菜单二级页 / 新游戏选档（v1.25）
一级页：开始游戏 / 设置 / 音乐 / 退出
开始游戏 -> 二级页：
  - 新游戏：SaveLoadPanel.Mode.NEW，列 3 个栏位
    - 空栏位 ->「开始新游戏」
    - 已有存档 ->「覆盖并开始」+ ConfirmationDialog 确认
    - 确认后 GameState.create_new_profile(slot)，写盘并进基地
  - 继续游戏：自动读取最近修改的存档栏位；无存档时禁用
  - 载入游戏：SaveLoadPanel.Mode.LOAD，只显示读取按钮
  - 返回
SaveLoadPanel 新增 Mode.FULL / LOAD / NEW：
  - 基地/暂停菜单仍用 FULL（保存 + 读取）
  - 主菜单载入用 LOAD
  - 主菜单新游戏用 NEW
详细说明见 docs/主菜单与存档.md。

5.41 导出地图修复（v1.25）
现象：编辑器地图正常，导出 exe 的 ContentRegistry 地图为 0。
原因 1：导出过滤只导出部分资源，动态扫描的 data/maps/*.tres / scenes/maps/*.tscn 没进 PCK。
  修复：export_presets.cfg 改为 export_filter="all_resources"。
原因 2：导出后的 PCK 里 DirAccess 列出的资源名是 xxx.tres.remap，旧扫描只认 .tres/.res。
  修复：ContentRegistry / MusicManager 扫描时先 trim_suffix(".remap")，再 load 逻辑路径。
验证：导出后运行 exe --headless，日志应为
  [ContentRegistry] ... 地图 2 ...
  [MusicManager] 已加载 3 首 BGM
详细说明见 docs/导出地图与资源.md。

5.42 HUD 当前武器贴图 / 备弹（v1.26）
HUD 新增：
  WeaponIcon（TextureRect）：当前 WeaponData.icon
  ReserveAmmoLabel：当前口径的背包备弹总数（不含弹匣）
WeaponController 新增：
  get_current_weapon() / get_current_weapon_state() / get_current_reserve_ammo()
刷新时机：切枪、开火/换弹、背包变化
没有武器或 icon 为空时：图标为空，备弹 0
PickupItem：
  icon 存在 -> Sprite3D（IconSprite），隐藏灰盒 Mesh
  icon 为空 -> 灰盒 + 名字标签
  HUD 与地面掉落物共用 ItemData.icon
ItemData 已有 @export var icon: Texture2D；所有物品子类继承，不需要另加接口。
详细说明见 docs/武器贴图与弹匣管理.md。

5.43 仓库/背包弹匣管理（v1.26）
基地仓库/背包武器行右键：
  - 退出弹匣：magazine_ammo 对应的子弹放回背包/仓库，弹匣清零
  - 装填：从仓库/背包找同口径弹药，补到弹匣容量（含配件扩容）
  - 拖拽：同口径弹药拖到武器行直接装填，只消耗被拖的那一堆
局内 Tab：
  - 背包武器/武器槽右键同样支持退出/装填
  - 弹药拖到背包列表的武器行可装填
  - 退出子弹优先放回背包；空间不足提示
所有操作立即 _persist()/刷新，并写入存档。
详细说明见 docs/武器贴图与弹匣管理.md。

5.44 下一步建议（v1.26）
优先级：
  1. 补物品/武器 icons 和第一人称武器图（HUD + 掉落物立即受益）
  2. 仓库/背包分类、排序、拖拽反馈、堆叠拆分
  3. 新地图敌人/撤离点/掩体、经济/掉落平衡
  4. 导出冒烟测试自动化、版本号
  5. P11-A ModLoader 或任务/经济深度
详细见 docs/下一步建议.md。

5.45 地图制作指南（v1.27）
唯一地图文档：docs/地图制作指南.md
合并旧《GridMap 地图制作指南》+《地图模板与场景复用》，已删除旧文件。
覆盖：
  - 复制 map_template.tscn -> 地形/玩家/刷怪点/巡逻/撤离点/导航
  - GridMap 调色板、MeshLibrary、调色板 id 稳定性、命令行生成
  - MapData 字段、min_level 解锁（不再依赖 unlocked_maps）
  - 基地/主菜单当前流程、F6 直接测试、F1 刷新敌人
  - 导出 all_resources + PCK .remap 扫描
  - 检查清单、常见问题、相关文件
导航要点：
  - 模板默认 nav_region.gd 生成 36×36 矩形导航
  - GridMap/复杂地图：移除脚本，在 NavigationRegion3D 里 Bake NavigationMesh
  - 刷怪点离玩家 < min_spawn_distance 会被过滤；标记不足会限制实际刷怪数

5.46 武器快捷键 / 4 槽（v1.28）
槽位：
  0/1 长枪（weapon_class = LONG）
  2 手枪（WeaponData.is_pistol()：tags 含 pistol 或 手枪）
  3 近战（WeaponData.is_melee()：class MELEE 或 tags 含 melee/近战）
快捷键：
  - 存在 WeaponState.hotkey，-1 未绑定，0~9 表示 1~0
  - 默认按槽位分配 1/2/3/4，占用时找下一个空键
  - Tab 武器槽下方「快捷键 x」按钮 -> 1~0 菜单 / 清除
  - 同一快捷键会从其他武器移除
  - 已删除 weapon_1/2/3 输入动作；WeaponController._unhandled_input 直接处理数字键
  - hotkey 随武器存档
Profile / SaveSystem：
  - equipped_weapons 4 槽；旧档自动补齐
  - WeaponState.to_dict/from_dict 带 hotkey
详细说明见 docs/武器快捷键与近战.md。

5.47 近战槽 / 临时近战武器 / 近战技能（v1.28）
数据：
  data/weapons/melee_test_blade.tres
    weapon_class=MELEE, tags=["melee"], melee_damage=30, range=2.4, arc=90, max_ammo=0
  新游戏默认装到槽 3；旧档 F1 DebugPanel ->「给近战测试武器」
攻击：
  - 相机前方扇形，距离/角度判定 + World 层射线遮挡
  - 每次攻击有 fire_rate 冷却，不消耗子弹
  - 伤害 = melee_damage * (1 + 0.10 * (melee 等级 - 1))
技能：
  data/skills/melee.tres（id=melee，10 级）
  - 近战挥砍：武器标签 melee +0.5 经验
  - 命中 +2、击杀 +25（SkillSystem 按当前武器是否为近战分流）
  - 远程命中/击杀仍加 shooting
HUD：
  - 近战武器 ammo 显示「近战」，备弹显示「近战武器」
详细说明见 docs/武器快捷键与近战.md。

5.48 音乐循环提前重置修复（v1.29）
现象：音乐没播完就从头开始。
原因：
  - 导入 WAV 的 compress/mode=2（QOA/ADPCM 压缩）
  - AudioStreamWAV.data.size() 是压缩字节数，不是 PCM 帧数
  - 旧 _prepare_loop_stream 用 data.size / bytes_per_frame 算 loop_end，偏小
  - MoonlightIII 实际 247.5s / 48000Hz = 11,880,000 帧；旧值 4,798,424 帧，约 100 秒就重置
修复：
  - 用 wav.get_length() * wav.mix_rate 计算真实帧数
  - 保留 data.size 回退，仅用于极短/未加载的 PCM
  - 默认层和战斗层都走同一函数
验证：
  - MusicRunner 新增「压缩 WAV 循环点使用真实时长」回归检查
详细说明见 docs/音乐播放器与战斗音乐.md「WAV 循环点」。

5.49 互动提示 / 多物体选择（v1.30）
提示：
  - 准星看到尸体/掉落物，HUD 显示「按 E 互动：...」
  - PickupItem: 拾取 + 物品名 + 数量
  - Enemy: 只有 is_dead() 才显示「搜刮 + 敌人名」
  - 其他对象实现 get_interact_label()/get_interact_position() 即可接入
多物体：
  - Player 每物理帧在相机前方 0.8/1.4/2.0/2.6/3.2m 做球形查询（半径 0.45）
  - 收集尸体/掉落物，World 层射线遮挡，按距离排序
  - 2 个以上显示列表，滚轮上/下切换，E 与选中项互动
  - 1 个只显示提示
代码：
  - Player._update_interaction_targets / _handle_interact / _cycle_interact
  - HUD._build_interact_ui / show_interact / hide_interact
  - PickupItem/Enemy 的 get_interact_label/get_interact_position
详细说明见 docs/互动提示与多物体选择.md。

5.50 正式更名 / 文件夹 / 存档迁移（v1.30）
名称：
  - 英文：Project: Zero-G
  - 中文：零重力计划
  - project.godot config/name、主菜单 Title/Subtitle、export preset/product_name 已更新
文件夹：
  - D:\doomlike\Project Zero-G
  - Windows 不允许半角冒号，所以文件夹用 "Project Zero-G"
导出：
  - preset 名 Project-Zero-G
  - 输出 ../Project-Zero-G.exe
GitHub：
  - 目标仓库名 Project-Zero-G
  - 本地 remote 已指向 https://github.com/Usinmosin/Project-Zero-G.git
  - 需在 GitHub 网页 Settings -> Rename 把旧仓库改名
存档迁移：
  - 新 user data 路径：%APPDATA%\Godot\app_userdata\Project- Zero-G
  - 已把旧 profile_*.json / settings.cfg 复制过去，启动能读到原存档
注意：
  - 改名后旧 user data 目录只是备份，不再使用
  - 测试副本仍用 doomlike_devtest，不会碰正式存档

5.51 配件 2D 图层（v1.31）
目标：改造后在武器 Sprite 上显示配件，但素材不足时不显示、不报错。
数据：
  AttachmentVisualData:
    weapon_id（空=通用）、frames: SpriteFrames、texture: Texture2D、
    offset、scale、rotation、z_index、behind、hide_on_animations
  AttachmentData.visuals: Array[AttachmentVisualData]
    - 先匹配 weapon_id，再匹配通用
    - frames 优先于 texture
    - 两者都空 -> 无美术 -> 不创建图层
    - 旧 weapon_overlay 仍兼容，自动转静态层
WeaponView:
  set_attachment_visuals(visuals)
    - frames -> AnimatedSprite2D
    - texture -> Sprite2D
    - 清空旧层、设置 offset/scale/z/behind
  _sync_attachment_layers:
    - 跟随底枪 animation/frame
    - 缺动画回退 idle/第一个
    - hide_on_animations 控制显隐
WeaponController._refresh_attachment_overlay:
  遍历 installed_attachments，收集所有有美术的 visual，重建图层。
成本：
  - 3 个配件 = 3 层，不需要为组合画完整枪
  - 静态配件可只画 1 张；逐帧配件才需要帧
详细说明见 docs/配件2D图层.md。

5.52 塔科夫式部位生命 / 装备覆盖（v1.32）
部位：
  - HealthComponent 7 部位：head/thorax/stomach/left_arm/right_arm/left_leg/right_leg
  - 默认占比 20/35/15/7.5/7.5/7.5/7.5，按 max_health 缩放
  - 头或胸归零 = 死亡；其他部位归零 = 黑肢
  - 黑肢继续受伤 *0.5 转移到胸
  - 医疗品 heal() 优先补胸/头/腹/四肢；黑肢需要未来手术
命中：
  - 按相对角色局部坐标：头/腿/手/腹/胸
  - head_height / leg_height / stomach_height / arm_width 可调
护甲：
  - EquipmentComponent.get_armor_for_part(part_id)
  - 头盔→头；身体→胸腹；手套→左右手；护腿→左右腿
  - GearData.armor_profile 可按部位覆盖不同护甲值
  - 减伤仍为 armor/(armor+50)，上限 75%
装备槽：
  - 保留 armor/helmet/rig（存档/测试兼容），新增 hands/legs
  - UI 显示：身体护甲/头部/手部/腿部/弹挂
  - body 装备 covered_slots 可覆盖 head/hands/legs，锁定对应槽
  - 非 body 装备的 covered_slots 忽略，不能覆盖其他部位
  - 基地/局内装备 UI 显示“被身体装备覆盖”，拖入会被拒绝
敌人：
  - enemy.tscn 挂 HealthComponent；Enemy.take_damage 走部位系统
  - EnemyData 新增 hands_item / legs_item
未来扩展：
  - BodyModifierData + HealthComponent.body_modifiers：变异/器官/义体生命修正
  - EquipmentSlotData.Kind.CYBERWARE：独立义体槽，不与身体装备共用部位
详细说明见 docs/部位生命与装备覆盖.md。

5.53 角色档案 UI（v1.33，v1.34 修正）
入口：
  - 基地顶栏“角色”按钮
  - 局内 Tab 面板标题栏“身体改造”按钮
基地页面：
  - 总览：总等级、行动/撤离/击杀、技能/已安装身体改造/可用改造数量、技能概览
  - 技能：所有技能等级/满级/经验/升级所需；满级金色
  - 身体改造：已安装 + 可用，按身体变异/器官改造/义体分类
局内限制：
  - 打开直接进入身体改造页
  - 隐藏总览/技能页签
  - 不显示总等级、不显示技能页
数据：
  - Profile.skills / SkillSystem（基地技能与等级）
  - Profile.body_modifications + ContentRegistry.all_body_mods()
  - BodyModifierData：category / part_id / health_bonus / damage_multiplier
  - Player 把已安装改造写入 HealthComponent.body_modifiers
按键：
  - 基地：技能/身体改造页 Tab -> 总览；总览 Tab -> 关闭角色回基地
  - 局内：Tab -> 关闭身体改造回 Tab 面板；Esc -> 关闭角色 + Tab 面板
  - 基地 Esc -> 关闭角色，基地保留
  - CharacterPanel._input 消费 Tab/Esc，避免和 UiState 冲突
详细说明见 docs/角色档案.md。

============================================================
6. 核心数据类规范
============================================================
ItemData：id, display_name, description, icon, volume, weight, max_stack, base_value, item_type, caliber
WeaponData (extends ItemData)：weapon_class, fire_rate, max_ammo, reload_time, auto_fire,
  max_durability, durability_loss_per_shot, pellets_per_shot, spread_angle,
  projectile_scene, sprite_frames, shoot_sound, reload_sound, bolt_sound, bolt_action, tint_color,
  recoil_pitch, recoil_yaw, recoil_max_pitch, recoil_recovery, recoil_view_kick,
  ergonomics, modding_enabled, mod_slots, tags,
  mod_tag_exp_multiplier, skill_exp_per_shot, two_stage_reload, reload_stage_split,
  melee_damage, melee_range, melee_arc_deg
WeaponModSlotData：id, display_name, enabled, allowed_tags: Array[String], description
WeaponState：magazine_ammo, current_durability, loaded_ammo_id, hotkey,
  reload_stage, reload_stage_remaining, installed_attachments: Array[String]
AttachmentData (extends ItemData)：slot_id, granted_tags, weapon_overlay, visuals,
  ergonomics_delta, recoil_pitch_mult, recoil_yaw_mult, recoil_recovery_mult,
  weight_delta, magazine_ammo_bonus, fire_rate_mult
AttachmentVisualData：weapon_id, frames, texture, offset, scale, rotation, z_index,
  behind, hide_on_animations
AmmoData (extends ItemData)：damage, projectile_speed, gravity, whiz_sound（口径来自基类 caliber）
GearData (extends ItemData)：gear_slot, armor_value, extra_capacity
ConsumableData (extends ItemData)：heal_amount, use_time, use_text
ItemStack：item: ItemData, count: int, weapon_state: WeaponState
EquipmentSlotData：id, display_name, kind（WEAPON_LONG/WEAPON_SIDEARM/GEAR）, gear_slot, order
EquipmentLayoutData：id, display_name, slots: Array[EquipmentSlotData]
NpcData：id, order, display_name, title, description, portrait, accent_color,
  shop_entries: Array[NpcShopEntryData], buy_ratio, sell_ratio, buy_types,
  max_affinity, affinity_per_trade, affinity_per_extraction
NpcShopEntryData：item, price_multiplier, min_affinity, required_map_id, unlock_hint
EnemyData：id, display_name, max_health, move_speed, tint_color, corpse_volume,
  behavior（MELEE/RANGED）, sight_range, attack_range, attack_interval, attack_damage,
  preferred_range, retreat_range, fire_interval, accuracy_spread_deg, aim_height,
  sight_angle_deg, hearing_range, search_duration, patrol_wait,
  equipment_layout, primary_weapon, sidearm, armor_item, helmet_item, rig_item,
  carried_items, ammo_drop_id, ammo_drop_count, loot_table, weapon_pool（预留）
SkillData：id, display_name, max_level, base_exp, exp_multiplier
MapData：id, display_name, scene, min_level, enemy_count_range,
  enemy_scene, enemy_roster: Array[EnemyData]（旧兼容）, enemy_roster_ids: Array[String],
  min_spawn_distance, raid_time_limit, extraction_hold_time
LootEntryData：item, weight, min_count, max_count
LootTableData：id, min_rolls, max_rolls, entries: Array[LootEntryData], guaranteed: Array[LootEntryData]
MusicTrackData：id, display_name, scene_group, priority, stream, volume_db, fade_in, fade_out, loop, bus,
  combat_stream, combat_volume_db, combat_fade_in, combat_fade_out
EconomyConfig：sell_ratio, buy_ratio, min_price, extraction_base_reward, extraction_bonus_ratio
HealthComponent（Node）：max_health, current_health, armor_provider_path, armor_softness,
  max_armor_reduction, use_hit_zones, head_height, leg_height, head_multiplier, leg_multiplier,
  body_modifiers（BodyModifierData 数组）, part_health_bonus, part_damage_multiplier
BodyModifierData：id, display_name, description, category（MUTATION/ORGAN/CYBERWARE）,
  part_id, health_bonus, damage_multiplier, tags
Profile：version, stash, equipped_weapons（固定 4 格，可含 null）, backpack,
		 equipment（槽位 id -> ItemStack）, skills, body_modifications,
		 npc_affinity（{npc_id: int}）, unlocked_maps,
		 currency, death_drop_mode, stats{raids, extractions, kills}

当前 .tres：
  data/items/ammo_9mm.tres（ammo_9mm，9mm，堆叠 60）
  data/items/ammo_762.tres（ammo_762，7.62）
  data/items/medkit.tres（medkit，ConsumableData，回血 50）
  data/items/bandage.tres / stim_pack.tres（ConsumableData，回血 20 / 80）
  data/items/armor_plate.tres / helmet_scav.tres / gloves_scav.tres / pants_scav.tres / heavy_suit.tres（GearData）
  data/body_modifications/mut_iron_skin.tres（身体变异）/ organ_second_heart.tres（器官改造）
  data/weapons/pistol.tres（pistol_m9，SHORT，9mm，12 发，后坐 2.4/0.55/7/12/9）
  data/weapons/rifle.tres（rifle_ak，LONG，7.62，30 发，后坐 1.5/0.5/14/5/5）
  data/maps/graybox.tres（map_graybox，灰盒空间站，600 秒，撤离 5 秒，3~5 敌人）
  data/equipment/player_layout.tres / humanoid_layout.tres
  data/enemies/melee_scav.tres / ranged_scav_rifle.tres / ranged_scav_pistol.tres
  data/loot/loot_scav_common.tres / loot_scav_rifle.tres / loot_scav_pistol.tres
  data/economy/economy.tres（EconomyConfig：买卖比例/撤离津贴）
  data/gridmap/space_station_meshlib.tres

============================================================
7. 远期系统规划与模块化预留（极高优先级）
============================================================
警告：当前处于原型阶段，以下功能暂不实现，但代码必须遵循模块化组件思想。

7.1 极致的数据驱动扩展（零代码添加内容）
添加新物品：data/items 新建 .tres 填数据（ContentRegistry 自动扫描注册，core: 命名空间）
添加新武器：data/weapons 新建 .tres 拖入音效和动画，填“后坐力”分组
添加新弹药/口径：新建 AmmoData，填 caliber；换弹与开局弹药推断会自动找到它
添加新装备：新建 GearData，填 gear_slot；新槽位加到 EquipmentLayoutData
添加新技能：data/skills 新建 SkillData，并拖进 player.tscn 的 SkillSystem.all_skills
添加新地图：data/maps 新建 MapData 绑定场景；场景里放 enemy_spawn Marker3D
添加新敌人：复制 data/enemies/*.tres 改数值/装备/颜色；全新行为才加状态脚本
添加新掉落表：data/loot 新建 LootTableData + LootEntryData
未来武器改造：WeaponState 将加入 attachments: Array[ItemData]
详细操作见 docs/如何添加武器和物品.md

7.2 硬核健康系统与身体改造（塔科夫式）
当前预留：take_damage(amount, hit_position, hit_direction) 三参数接口绝不能删。
未来重构：单一 _health 抽离为 HealthComponent（组件节点）。
致死规则：头/胸归零死亡；四肢归零变黑肢（移速/瞄准 Debuff 待接）；黑肢继续受伤转到胸。
植入物/义体：BodyModifierData 已预留生命修正接口；EquipmentSlotData.Kind.CYBERWARE 预留独立槽。
护甲减伤：GearData.armor_value / armor_profile 已接入 HealthComponent 按部位减伤。

7.3 其它预留
货币与商人（Profile.currency 已有，暂无来源/去处）
死亡掉落模式（Profile.death_drop_mode 已有，逻辑待接）
武器耐久（WeaponState.current_durability 已存档，掉耐久逻辑暂时注释）
后坐力扩展（连发递增、蹲下减后坐、屏震/枪口火焰）
弹挂扩容（GearData.extra_capacity 已有，等背包扩容逻辑）
AI 感知/导航（视锥、遮挡、听觉、NavigationAgent3D）

7.4 模块化解耦建议（参考市面游戏，按投入产出排序）
1. 战利品表服务（塔科夫 / 暗黑破坏神）：LootService 已起步，后续加权重、必掉、容器等级、保底
2. 感知系统（猎杀：对决 / 潜行者）：SightComponent（视锥 + 遮挡）+ HearingComponent（脚步/枪声），
   输出“最后已知位置”给状态机；现在敌人是距离内必定发现、无遮挡判断
3. 导航与巡逻（光环 / 潜行者）：NavigationAgent3D + NavigationRegion3D + 巡逻点；chase 改寻路，
   丢失目标后加 search 状态
4. AI 导演 / 遭遇节奏（求生之路）：EncounterDirector 控制刷怪波次、资源投放、压力曲线
5. 生命与护甲组件（塔科夫）：HealthComponent + 部位命中，护甲按 armor_value 吸收伤害
6. 武器改造 / 附件（塔科夫 / COD 枪匠）：WeaponState.attachments，静态数据描述兼容性与属性修正
7. 存档版本与迁移（长线游戏）：Profile.VERSION + 迁移函数；临时文件 + 重命名原子写；自动备份
8. 音频与声音传播（猎杀：对决 / 叛乱）：脚步/换弹/枪声分 AudioBus，距离衰减与遮挡；接 AI 听觉
9. 事件分域（通用）：EventBus 只放跨场景全局事件；局部交互用节点信号
10. 数据校验工具（通用）：编辑器插件扫描 .tres，检查空 id/重复 id/装备槽/掉落表引用错误
11. 本地化 / 主题 / 按键重绑定（通用）：UI 文本走 tr()，统一 Theme，InputMap 重映射
12. 自动化测试（通用）：headless 测试副本跑集成/手感/敌人测试；后续加地图/掉落表校验

7.5 Mod 支持规划（v1.9 立项，P10-A/P10-B 已实现）
目标：玩家能用和官方一样的数据流程加地图 / 武器 / 敌人 / 物品，官方内容也走同一套注册表。
计划见 docs/Mod 支持规划.md，关键设计：
  - 内容包：user://mods/<id>/ + mod.json（id/版本/依赖/加载顺序/content_api）
  - ModLoader：扫描、校验、加载 .pck（ProjectSettings.load_resource_pack），单个 Mod 失败不影响启动
  - ContentRegistry：命名空间 id（core:xxx / modid:xxx）、别名、冲突检测（P10-A 已完成）
  - 存档：存完整 id，未知 id 生成占位物不崩档；原子写入 + 备份
  - 地图 Mod：MapData + 场景 + enemy_spawn Marker3D；敌人 Mod：EnemyData + 装备 + 掉落表
  - 安全：GDScript 无可靠沙箱，先只支持数据型 Mod，脚本型需用户显式确认
分阶段：
  P10-A ✅ 物品 ContentRegistry + core: 命名空间 + 旧档别名
  P10-B ✅ 地图/敌人/NPC/掉落/装备布局注册；基地地图列表与刷怪池走 Registry
  P11 ModLoader/.pck -> P12 Mod 管理器/脚本 Mod
现阶段加内容仍按 docs/如何添加武器和物品.md，所有资源放标准目录，短 id 保持稳定。

============================================================
8. 实施路线（当前计划）
============================================================
P8 基地场景 ✅ 已完成
v1.7 射击手感 ✅ 已完成（武器摆动 / 后坐力）
v1.8 地图工具 / 装备栏 / 敌人 AI ✅ 已完成（GridMap 插件、装备栏、状态机、黄色远程敌人、装备搜刮）
v1.9 动画 / 动态刷怪 / 掉落表 / 内容文档 ✅ 已完成（fire 重播、reload 缩放、子弹无横移惯性、LootService）
v1.10 主菜单 / BGM / 设置 / 场景复用 / 地图模板 ✅ 已完成（菜单启动、MusicManager、独立 HUD/RaidUI、map_template）

v1.11 Tab 装备+背包 / AI / 经济 / 护甲 ✅ 已完成
v1.12 NPC 商人 / 好感度 / 立绘 / 医疗物品 ✅ 已完成（军需官/医疗官、独立货架、好感度解锁）
v1.13 ContentRegistry / 命名空间 / 旧档兼容 ✅ 已完成（P10-A：core: id、短 id 别名、完整 id 存档）
v1.14 P10-B 内容注册表扩展 ✅ 已完成（地图/敌人/NPC/掉落/装备布局注册、地图列表与刷怪池走 Registry）

P9 体验项（后续）
1. 仓库体验：物品排序、分类 Tab、右键菜单、拖拽高亮与音效、仓库容量扩展
2. UI 打磨：统一 Theme（按钮/面板 StyleBox）、中文字体、按键提示
3. 音频：脚步/换弹/搜刮/撤离音效细化；枪声/脚步声与 AI 听觉联动调参
4. 导出准备：ContentRegistry 靠 DirAccess 扫 res://；已处理 PCK 的 .remap 文件名，导出用 all_resources（v1.25）
5. 武器改造：attachments；中文本地化与按键重绑定
6. 更真实的 AI：GridMap 导航烘焙、掩体/包抄、AI 导演

P10 Mod 支持（详见 docs/Mod 支持规划.md）
1. ✅ P10-A ContentRegistry 包裹 ItemDatabase，core: 命名空间 + 旧档别名 + 完整 id 存档
2. ✅ P10-B 地图/敌人/NPC/掉落/装备布局注册；基地地图列表与刷怪池走 Registry
3. P11 ModLoader 扫描 user://mods + .pck 挂载 + 依赖/顺序/冲突
4. P12 Mod 管理器 UI、缺失内容占位、原子存档/备份、脚本型 Mod 的风险提示

更远的规划
- 基地 3D 化（现在是纯 UI）
- 多地图与地图解锁；GridMap 正式关卡
- AI 导演 / 遭遇节奏（参考求生之路）
- 任务与合约系统
- 多人/联机（远期，目前是单机）

============================================================
9. 附录：关键约定与已知坑（重中之重）
============================================================
9.1 编码约定
缩进：使用 Tab。
信号：小写下划线，如 enemy_killed。
节点声明：场景根节点类型必须与脚本 extends 一致。
类型化数组：Array[ItemStack] 不能直接赋普通 Array，必须 out.assign(tmp_array)。
全局信号必须 @warning_ignore("unused_signal")。
私有约定：服务层以 _ 开头的方法只给内部/同项目工具用，跨模块优先找公开接口。

9.2 场景与 UID
修改/重写 .tscn 时，保留文件头部的 uid="uid://..."（如 base.tscn = uid://cjci1cgmbktt4，pause_menu.tscn = uid://cuj3drm5pa0kc）。
丢掉 uid 会让引用它的场景报 invalid UID 警告并退回按路径加载（能跑，但刷警告）。
新建场景可以不带 uid，Godot 首次保存时会自动分配。
移动 .tscn 后必须手动改 preload/引用路径（坑 15）。

9.3 已知限制
- 局内暂停菜单保存会把“当前局内状态”写进所选栏位；阵亡后内存回滚仍正确，但磁盘上那份局内档会留着。
- 直接 F6 运行 main.tscn 时没有基地快照，RaidSession 会自己备份并刷默认池；WeaponController 在没武器时送手枪。
- 灰盒图只有一张，动态刷怪数量 3~5；地图数量/敌人池都在 MapData。
- 基地 UI 没有 Theme 资源，用的是 Godot 默认主题。
- 技能只有 3 个（射击/换弹/搜刮），基地只显示总等级。
- 仓库无容量限制；背包限制在 player.tscn 的 Inventory 节点（20/30）。
- 玩家护甲（armor_value）已参与减伤；敌人护甲目前仍然只是搜刮物，不参与减伤。
- AI 有视锥/遮挡/听觉/巡逻/搜索/导航；但导航是运行时矩形网格，GridMap 正式图需要烘焙，否则路径可能穿墙。
- 部位只分头/腿/躯干，没有独立肢体血量；HealthComponent 目前只给玩家，敌人仍是简单血量。
- 经济：NPC 商人货架是静态数据，没有库存/补货/限购；价格是固定公式；好感度只有交易/撤离两种来源。
- NPC 立绘目前是占位框；医疗品已可回血，但 use_time 只展示，实际立即生效。
- 丢弃的局内物品是灰色方块 + Label3D 灰盒，还没有 2D 美术；基地丢弃直接删除、无确认框。
- 武器改装只有数据接口/详情展示，没有附件物品、安装拆卸 UI、属性加成。
- 武器重量目前只参与背包负重和详情，不直接降低移速；人机功效只影响后坐/摆动，没有 ADS。
- 拉栓音效已接入数据，但当前手枪/AK 不是栓动武器（bolt_action=false）；敌人没有单独换弹/弹壳音效。
- 枪声/换弹等是 Freesound HQ MP3 preview 和 OGA WAV（CC0）；如需无损可去原页面下载原始 WAV。
- 配件系统已有数据 + 安装 UI；但还没有独立的配件安装动画，weight_delta 也未接移动惩罚。
- 标签技能只有等级/经验，没有加成；总等级包含所有标签技能。
- 4 个换弹动画目前是同一套 reload 素材的复制；两段式换弹在开始时已补弹，逐发装填未做。
- ContentRegistry 覆盖物品/敌人/地图/NPC/掉落/装备布局；地图列表与刷怪池走 Registry。
- MapData 仍兼容旧 enemy_roster；新地图建议用 enemy_roster_ids。
- 新存档写 `core:` 完整 id，旧版本游戏读不了（单向兼容：新读旧可以）。
- 未知 item_id 仍然会被丢弃并警告；占位物/Mod 缺失内容处理在 P12。
- ModLoader 尚未实现，Mod 仍不能从 user:// 自动加载。
- 移动射击的屏幕横向视差仍存在（相机平移导致），这是物理投影，不是子弹惯性。
- 三首 BGM 是程序生成的占位氛围音；MoonlightIII 已配置默认/战斗两首真实音乐，其余可替换 audio/music/*.wav。
- 战斗音乐双音源是同时 play()，不是采样级同步；战斗判定为任意敌人进入追击/攻击/搜索。
- 关闭关卡音乐后，进入 Raid 不切换曲目；但回到基地/主菜单仍会切回默认场景音乐。
- 拖拽“拖出界面丢弃”只在局内 Tab 面板启用；基地仍用右键丢弃。
- 当前所有物品 `.tres` 都还没填 `icon`，HUD 武器图标为空、地面掉落物仍用灰盒；填入后自动生效。
- 基地的退出弹匣/装填是即时操作，没有换弹动画/音效。
- 弹匣管理只支持同口径弹药，没有独立“弹匣物品”。
- 近战测试武器没有正式贴图/动画/音效；目前是相机前扇形判定，后续替换美术。
- 近战伤害公式是线性的 10%/级，尚未做技能树/曲线配置。
- 主菜单「开始游戏」进入二级页：新游戏（选栏位，覆盖需确认）/ 继续游戏（最近存档）/ 载入游戏。
- 地图模板里的玩家出生点是直接移动 Player 节点，还没做 player_spawn Marker 系统。

9.4 踩坑记录总表（重开对话必看）
# | 坑名 | 应对方案
1 | Autoload 信号重复连接 | 场景重载后 connect 会报错。必须加 if not sig.is_connected(cb): 保护
2 | Process Mode 沿树继承 | GameManager 挂在 Main 子节点而非根，否则暂停时整棵树继续运行
3 | HUD Control 拦截鼠标 | HUD 下的 Control 必须设 Mouse Filter = Ignore
4 | WeaponView 的 _sprite 为 null | WeaponController._ready 先于 WeaponView._ready，用 call_deferred 延迟执行
5 | CanvasLayer 不能作为 Control 子节点 | 设置菜单必须和 Dim 平级，用 %SettingsMenu 引用
6 | 不能覆盖原生 show() / hide() | 会触发警告。用 open() / close() 代替
7 | Impact 下粒子节点名 | impact.gd 用 $Particles 精确匹配
8 | 类型化数组赋值 | Array[ItemStack] 不能直接赋普通 Array，必须 out.assign(tmp)
9 | Variant 推断报错 | get_first_node_in_group() 不要用 := 推断，改为手动强转
10 | min() 推断报错 | 对比两个整数用 mini()
11 | UI 节点路径丢失 | 给节点开启 %UniqueName 并用 %Name 引用
12 | 3D 节点染色 | 不能用 modulate。需新建 StandardMaterial3D 赋给 material_override
13 | 找不到子弹容器 | main.tscn 的 Projectiles 节点加 Group projectiles
14 | class_name 冲突 | 全局不能重名
15 | 移动文件导致 preload 失效 | 移动 .tscn 后需手动修改 preload 路径
16 | 深拷贝与引用共享 | duplicate() 只是浅拷贝。深拷贝需写 _copy_stack 逐个新建对象
17 | 漏存子弹 ID | SaveSystem 必须存 weapon_state.loaded_ammo_id
18 | 代码执行顺序导致拦截失效 | 在 _on_save_load_pressed 中，如果前面有 return，后面的同步代码不会执行
19 | 读取空武器状态崩溃 | WeaponController 读档时必须判断 if src_stack.weapon_state != null:
20 | 重写 .tscn 丢了 uid | 重新加上原 uid
21 | 跨场景实例的 %UniqueName 归属 | 子场景里的 % 只找自己场景的 owner
22 | 自动存档把手动栏位冲掉 | 脏标记 + 出击/退出/手动保存才写盘
23 | 撤离点摆错位置 | 曾在出生点，进图 5 秒自动撤离；现在移到 (-28,0,0)
24 | 撤离点 Layer 写错 | collision_layer = 5 是第 1、3 层；正确是 16
25 | 结算界面与暂停菜单叠加 | RaidSession 结算前关闭 pause_menu 组，结算层 layer=20
26 | 用 --headless 测游戏会覆盖真存档 | 测试时把项目 config/name 改掉
27 | Inventory 位置 | P8 起 Inventory 内建在 player.tscn
28 | 移动射击“子弹被移动带偏” | 屏幕视差不是速度继承；inherit_player_velocity 默认 0
29 | 武器摆动只动 2D | WeaponSway 必须挂在 HUD/WeaponView 下，target_path 指向 WeaponSprite
30 | 后坐力节点路径 | RecoilComponent 必须挂在 Player 下，head_path=../Head、player_path=..
31 | 后坐力被 pitch 上下限截断 | 用 ±88°，只记录实际应用的旋转
32 | 后坐力没有出现 | 检查 WeaponController._recoil、开火是否走 _try_fire
33 | 脚本搬家后场景仍指向旧路径 | extraction_zone.gd 移到 scripts/entities 后场景没改，撤离报参数错误
34 | get_stack 与引擎方法同名 | EquipmentComponent 的 get_stack(slot_id) 与 Object 无参 get_stack 冲突；已改 get_slot_stack
35 | MeshLibrary.set_item_shapes 崩溃 | 4.7 必须传普通 Array 的 [Shape3D, Transform3D, ...] 交错数组
36 | GridMap 重新生成图块 id 变化 | 只追加、不改顺序/名字；大改前备份地图
37 | 敌人子弹打到玩家/玩家子弹打敌人 | 敌人子弹 mask=5，玩家子弹 mask=6
38 | 搜刮装备拿不下来 | 先 can_add 再 take；失败用 equip_item_back 放回
39 | 装备栏旧档兼容 | Profile.equipment 缺失时自动 {}；GearData 必须填 gear_slot
40 | 测试数据污染 | 每次清 user://doomlike_devtest
41 | 子弹带横向惯性 | inherit_player_velocity 默认必须 0；1 才会叠加玩家速度
42 | 连射时动画卡住 | play_fire 必须 stop→frame=0→play
43 | 换弹动画与时间不同步 | SpriteFrames 必须有 reload；play_reload(reload_time) 按总时长缩放
44 | 动态刷怪数量不对 | 检查 enemy_spawn Marker3D、enemy_container、MapData.enemy_count_range/roster
45 | 掉落表不生效 | entries 必须是 Array[LootEntryData]，item 不能空；EnemyData.loot_table 要拖表
46 | 直接 F6 没 MapData | RaidSession 用内置默认池（2~4 个）
47 | Mod 资源找不到 | 当前只扫 res:// 的 data/items 与 data/weapons；Mod 支持未实现
48 | 设置面板点不到/穿透 | settings_menu 的 Dim 必须是全屏 anchors_preset=15；之前只有 40×40
49 | 音量滑条没效果 | 滑条范围 0~1，Settings 会 clamp；超过 1 的部分没有意义
50 | BGM 不循环 | WAV 由 MusicManager 设置 loop；OGG/MP3 要在导入设置勾 Loop
51 | BGM 没声音 | 检查 Music 总线、设置音乐音量、曲目 id、MusicManager 是否在 Autoload
52 | 拆场景后 HUD 失效 | HUD 现在是 scenes/ui/hud.tscn，由 RaidUI 实例化；hud.gd 的 $ 节点路径只在 HUD 场景内有效
53 | 地图模板被改坏 | 复制 map_template.tscn 再做新图；不要直接改模板，也不要在每张图里复制 RaidUI
54 | 护甲不生效 | 检查 Player/HealthComponent 的 armor_provider_path 是否指向 EquipmentComponent；GearData 要有 armor_value
55 | 玩家血量测试不对 | 血量由 HealthComponent 管理；测试里改 max_health 后要 health_component.max_health=... 并 reset()
56 | 近战伤害异常低 | 近战 hit_position 不能传敌人自己的位置（会被判成腿部 0.75×）；传玩家胸口
57 | 头/腿倍率不对 | 命中点是玩家局部坐标；head_height=1.5 / leg_height=0.55，按胶囊高度调
58 | 敌人看不到玩家 | 检查朝向/视锥角度/sight_range；遮挡射线只挡世界层 4，墙的 layer 必须是 4
59 | 敌人听不到枪声 | EventBus.noise_emitted 是否连接；hearing_range；枪声 radius=35、脚步 radius=8
60 | 敌人不巡逻 | 场景里没有 enemy_patrol 组的 Marker3D；没有点会 idle 或直接追
61 | 导航穿墙/原地抖 | 运行时矩形 navmesh 只适合灰盒；GridMap 正式图要在编辑器 Bake NavigationMesh
62 | 商店买卖错位 | 每次交易后都要 refresh；不要缓存旧的仓库索引
63 | 撤离津贴没生效 | Economy Autoload 是否注册；finish_raid 是否 success；津贴在提交存档前写入
64 | Tab 面板装备槽为空 | 玩家要有 EquipmentComponent + player_layout.tres；槽位按 layout 动态生成
65 | NPC 不出现 | data/npcs 下有 NpcData 吗；id 为空/重复；看 NpcDatabase 加载数量
66 | NPC 货架为空 | NpcData.shop_entries 是否拖了 NpcShopEntryData；条目 item 是否为空
67 | 立绘不显示 | NpcData.portrait 是否为空；图片是否导入；占位字是否还在
68 | 好感度不保存 | Profile.npc_affinity 是否被 SaveSystem 序列化；交易后是否出击/退出/手动保存
69 | 好感度不涨 | affinity_per_trade / affinity_per_extraction 是否为 0；撤离是否 success
70 | 商品一直锁定 | min_affinity / required_map_id；看 UI 的锁定原因
71 | 收购列表不对 | NpcData.buy_types（军需官 [4,1,5]，医疗官 [2]；空=全收）
72 | NPC 顺序不对 | NpcData.order 小的在前；相同 order 按 id 排
73 | 旧 ShopPanel 报错 | v1.12 已移除 shop_panel，基地改用 MerchantPanel；不要保留旧引用
74 | 物品注册重复 | ContentRegistry 完整 id 重复会拒绝；检查 data/items、data/weapons 是否有同 id
75 | 旧存档读不到物品 | 短 id 别名应能解析；检查 .tres 是否改名/删除
76 | 新存档旧游戏打不开 | 新档写 core: 完整 id，单向兼容；回退版本要用旧档
77 | 短 id 变歧义 | core/mod 同名短 id 会返回 null；改用完整 id
78 | ItemDatabase 报错 | 它现在是 ContentRegistry 门面；确认 ContentRegistry Autoload 在其之前
79 | loaded_ammo_id 匹配失败 | 它可能是完整 id，背包 item.id 是短 id；比较用 canonical_id 或 get_item
80 | Mod 物品注册失败 | Mod 尚未实现；未来用 register_item(item, "modid")，item.id 不要带冒号
81 | 导出后物品/地图为空 | 确认 export_filter="all_resources"；扫描需去掉 PCK 的 .remap 后缀（v1.25 已修）
82 | 基地地图列表为空 | ContentRegistry 是否注册了 MapData；data/maps 下地图 id 是否为空
83 | MapData 刷怪池不生效 | 优先读 enemy_roster_ids；id 必须是 core:xxx 或可解析短 id；旧 enemy_roster 仍兼容
84 | 敌人 id 解析失败 | ContentRegistry 是否扫描 data/enemies；id 拼写；看警告“未知敌人 id”
85 | NPC 列表为空 | ContentRegistry 扫描 data/npcs；NpcDatabase 现在只是门面
86 | 掉落表找不到 | LootTableData.id 是否为空；data/loot 是否在扫描目录
87 | 装备布局注册失败 | EquipmentLayoutData.id 是否为空；data/equipment
88 | 右键菜单不弹出 | ItemUI 是否注册；BaseItemRow/槽位是否连接 context_requested；鼠标是否在 UI 上
89 | 右键“立即装备”无效 | 物品不是 WeaponData/GearData；没有可用槽位；源索引是否过期
90 | 查看详情为空 | ItemUI.show_info 收到 null stack；静态资源字段是否为空
91 | 使用不回血 | 只对 ConsumableData；基地不提供使用；生命已满不消耗
92 | 丢弃没有掉落物 | 局内才有 PickupItem；current_scene 是否存在；灰盒标签是否生成
93 | 装备卸下失败 | 背包空间不足；Base 回仓库，局内回背包
94 | 医疗数值不对 | ConsumableData.heal_amount；HealthComponent.heal 是否生效
95 | 敌人开枪没声音 | WeaponData.shoot_sound 是否为空；Enemy/ShootSound 节点；SFX 总线
96 | 改装接口不显示 | WeaponData.modding_enabled；slot.enabled；详情面板读的是 enabled 列表
97 | 人机功效没效果 | ergonomics 是否 0~100；RecoilComponent/WeaponSway 是否加载
98 | 武器模板被注册成物品 | 模板放 data/templates，不要放 data/weapons
99 | 重量不影响移速 | 当前版本只参与负重/展示，移速惩罚未实现
100 | 同一武器枪声不同 | 玩家/敌人都读同一个 shoot_sound；检查武器 .tres 是否一致
101 | 换弹没声音 | WeaponData.reload_sound；WeaponController/ReloadPlayer；SFX 总线
102 | 拉栓没声音 | bolt_action=true；bolt_sound；BoltPlayer
103 | 呼啸不响 | AmmoData.whiz_sound；敌人子弹 setup 传 whiz=true；3m 判定
104 | 弹壳声不对 | player.tscn 的 ShellDropPlayer AudioStreamRandomizer 指向 shell_drop.mp3
105 | 音效文件被删后引用报错 | 检查 .tres/tscn 是否还指向 shoot.wav / shell_drop.wav
106 | 音效音量差异大 | 各文件响度不同；可在 AudioStreamPlayer 或音频总线调
107 | 标签技能不涨经验 | tags 与 data/skills/<tag>.tres 的 id 是否一致；SkillSystem 是否扫描到
108 | 改装标签不生效 | 配件 granted_tags 是否填；接口 enabled；WeaponState.installed_attachments 是否已安装
109 | 改装标签经验没减益 | mod_tag_exp_multiplier；基础标签仍为 1.0
110 | 换弹动画不对 | 空仓 reload_empty / 未空仓 reload_tactical；缺动画会 fallback 到 reload
111 | 两段式不继续 | two_stage_reload=true；reload_stage / reload_stage_remaining 是否保留
112 | 两段动画仍然一样 | 现在 4 个变体是复制品，需要在 SpriteFrames 里替换素材

9.5 快速运行与调试
- F5 运行项目：进入主菜单；点“开始游戏”进二级页，再选新游戏/继续/载入
- 想直接看基地：主菜单 → 开始游戏；想单独调 Raid：打开 scenes/main.tscn 按 F6
- 存档目录：user://，实际路径 %APPDATA%\Godot\app_userdata\<项目名>\profile_<slot>.json
- 重置新档：删掉 profile_0.json 后启动，会生成带起始装备的默认档案
- 换地图：复制 scenes/maps/map_template.tscn → 改地形/刷新点/撤离点 → data/maps 新建 MapData
- 加武器/物品：docs/如何添加武器和物品.md
- 加 BGM：docs/如何添加BGM.md（data/music/*.tres + audio/music）
- 音乐播放器/战斗音乐：docs/音乐播放器与战斗音乐.md（combat_stream、CombatDirector）
- 物品拖拽：docs/物品拖拽.md（背包→槽位、拖出丢弃、错误取消）
- 主菜单/存档：docs/主菜单与存档.md（二级页、新游戏选档、覆盖确认）
- 导出地图：docs/导出地图与资源.md（all_resources + .remap 扫描）
- 武器贴图/弹匣：docs/武器贴图与弹匣管理.md（icon、HUD、退出/装填）
- 武器快捷键/近战：docs/武器快捷键与近战.md（1~0、4 槽、近战技能）
- 下一步建议：docs/下一步建议.md
- 地图制作/场景复用：docs/地图制作指南.md
- 经济/商店：docs/经济与商店.md（data/economy/economy.tres 调撤离津贴）
- NPC 商人/好感度/立绘：docs/NPC商人与好感度.md（data/npcs/*.tres）
- 物品命名空间/P10-A：docs/ContentRegistry 与命名空间.md（core: 完整 id、短 id 别名）
- 内容注册表 P10-B：敌人/地图/NPC/掉落/装备布局都从 ContentRegistry 取；新地图刷怪池用 enemy_roster_ids
- 物品右键/详情/医疗：docs/物品右键菜单与消耗品.md（ItemUI、ConsumableData、灰盒丢弃）
- 武器数据/改装/枪声：docs/武器数据与改装接口.md（人机功效、mod_slots、weapon_template）
- 音效来源/接入：docs/音效来源与许可.md（CC0 列表、枪声/换弹/拉栓/呼啸/弹壳）
- 武器标签/技能/换弹：docs/武器标签、技能与换弹动画.md（tags、reload_*）
- 配件/改装：docs/配件系统与改装.md（AttachmentData、AttachmentService、WeaponModPanel）
- Tab 装备+背包：局内按 Tab；3 武器槽 + 服装/护甲槽 + 背包
- AI 调参：data/enemies/*.tres 的 sight_range / sight_angle_deg / hearing_range / search_duration / patrol_wait
- 巡逻点：Marker3D 加 enemy_patrol 组；导航：Map/NavigationRegion3D（GridMap 地图要 Bake）
- GridMap：docs/地图制作指南.md
- Mod 规划：docs/Mod 支持规划.md（只规划，未实现）
- 动态刷怪：MapData.enemy_count_range / enemy_roster + 场景 enemy_spawn 组
- 掉落表：data/loot/*.tres，LootEntryData 配 item/weight/min_count/max_count，挂到 EnemyData.loot_table
- 子弹惯性：Player/WeaponController 的 inherit_player_velocity 默认 0，不要随手改 1
- 调手感：WeaponSway 节点、WeaponController 的 inherit_player_velocity、data/weapons/*.tres 后坐力分组
- 设置：主菜单/基地顶栏/暂停菜单都能打开；音量/全屏立即生效并保存
- 用 --headless 做自动化测试时，务必复制项目并改 config/name，否则会覆盖真实存档

9.6 输入映射表
动作名 | 按键 | 用途
move_forward / back / left / right | W/S/A/D | 移动
jump | Space | 跳跃
fire | 鼠标左键 | 开火
reload | R | 换弹
1 / 2 / 3 / 4 / 5 / 6 / 7 / 8 / 9 / 0 | 数字键 1~0 | 切换绑定了该快捷键的武器（Tab 里设置）
drop_weapon | G | 丢弃当前武器
interact | E | 拾取物品/搜刮尸体
inventory | Tab | 打开背包面板
debug_menu | F1 | 打开开发者测试面板（仅 Raid 场景）
ui_cancel | Esc | Raid：暂停菜单；基地：关闭当前面板

============================================================
文档版本：v1.34
最后更新：2026-11-14，完成 v1.34（角色档案“改造”修正为身体变异/器官，局内隐藏等级/技能，body_modifications 存档与生命修正）；P8 / v1.7~v1.33 内容保持有效。
下一阶段：补身体改造安装/卸下 UI、黑肢手术、装备耐久。
