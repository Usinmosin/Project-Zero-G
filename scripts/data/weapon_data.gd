extends ItemData
class_name WeaponData

# 武器数据。继承 ItemData，所以自带 id / display_name / volume / weight / caliber 等。
# 注意：原来的 weapon_name 已统一为继承来的 display_name。

enum WeaponClass {
	LONG = 0,   # 长枪（主武器）
	SHORT = 1,  # 短枪（副武器）
	MELEE = 2,  # 近战武器
}

enum FireMode {
	SEMI = 0,   # 单发 / 半自动
	AUTO = 1,   # 连发 / 全自动
	DOUBLE = 2, # 双击发：一次扣 2 发，两发弹丸同时出膛（双管）
}

@export var weapon_class: WeaponClass = WeaponClass.LONG
@export var series: StringName = &""   # 武器系列（配件只跟同系列通用；空 = 未分类/全通用）

# 射击参数
@export var fire_rate: float = 0.15
@export var max_ammo: int = 30
@export var reload_time: float = 2.0
#@export var damage: float = 10.0 #已经通过子弹决定伤害。
@export var auto_fire: bool = true

@export_group("射击模式")
@export var has_special_fire_mode: bool = false   # 总开关：是否允许 B 切换特殊射击模式
@export var can_toggle_single_auto: bool = false  # 是否允许 单发 <-> 连发
@export var can_toggle_single_double: bool = false # 是否允许 单发 <-> 双击发（双管）

@export_group("枪管耐久")
@export var max_durability: float = 1000.0    # 枪管耐久上限（沿用旧字段名，存档兼容）
@export var durability_loss_per_shot: float = 5.0 # 枪管每发损耗
@export_range(0.0, 1.0, 0.05) var durability_accuracy_threshold: float = 0.6 # 枪管低于该比例开始掉精度
@export var durability_max_spread_multiplier: float = 2.0 # 枪管耐久为 0 时的散布倍率

@export_group("枪机 / 枪栓耐久")
@export var has_action: bool = true          # 双管霰弹枪等没有枪机/枪栓，直接关掉
@export var action_max_durability: float = 1000.0
@export var action_loss_per_shot: float = 1.5
@export var jam_threshold: float = 0.2       # 枪机耐久低于该比例开始有卡壳风险（预留，暂不触发）
@export var jam_chance: float = 0.0          # 枪机磨损到 0 时每发卡壳率（预留，暂不触发）

# 霰弹枪等“多发”由 AmmoData.pellets_per_shot 决定，武器只负责散布
# 基础散布（度）：0 = 绝对精准；配件（枪管/枪口/握把等）会在它基础上加减
# 实际值 = (spread_angle + Σ配件 spread_delta) × Π配件 spread_mult
@export var spread_angle: float = 0.0      # 散布角度（0表示绝对精准，霰弹枪可填 5.0 ~ 10.0）

@export_group("近战")
@export var melee_damage: float = 25.0     # 近战基础伤害（技能会加成）
@export var melee_stamina_cost: float = 8.0 # 每次挥砍基础体力消耗
@export var melee_range: float = 2.2       # 近战距离（米）
@export_range(10.0, 180.0, 1.0) var melee_arc_deg: float = 90.0  # 近战扇形角度

# 资源引用
@export var projectile_scene: PackedScene
@export var projectile_visual: ProjectileVisualData   # 空 = 用默认弹丸样式
@export var sprite_frames: SpriteFrames
@export var shoot_sound: AudioStream
@export var reload_sound: AudioStream
@export var bolt_sound: AudioStream
@export var bolt_action: bool = false          # 栓动武器：开火后播放拉栓声

@export_group("枪口火光")
@export var muzzle_flash_energy: float = 5.0       # 开火瞬间点光强度；0 = 不发光
@export var muzzle_flash_range: float = 6.0        # 照亮半径（米）
@export var muzzle_flash_color: Color = Color(1.0, 0.72, 0.35, 1.0)  # 暖色火光
@export var muzzle_flash_decay: float = 0.1        # 从最亮到熄灭的秒数

@export_group("换弹动画")
@export var two_stage_reload: bool = false     # 两段式换弹（单管霰弹枪等）
@export_range(0.1, 0.9, 0.05) var reload_stage_split: float = 0.45  # 第一段占总换弹时间的比例
@export var reload_animation: StringName = &"reload"                 # 通用换弹
@export var reload_empty_animation: StringName = &"reload_empty"     # 空仓换弹
@export var reload_tactical_animation: StringName = &"reload_tactical" # 战术换弹
@export var reload_stage_1_animation: StringName = &"reload_stage_1" # 第一段：退壳
@export var reload_stage_2_animation: StringName = &"reload_stage_2" # 第二段：装填

@export_group("逐发装填")
@export var per_round_reload: bool = false       # 逐发装填：管式弹仓/栓动步枪
@export var per_round_load_time: float = 0.55    # 每装一发耗时（秒）
@export var per_round_animation: StringName = &"reload_stage_2"  # 每发播放的动画
@export var per_round_sound: AudioStream         # 每发装填音效（空=用 reload_sound）
# 弹匣低于该值时改为「一次装填多发」，>= 该值时逐发装填；0 表示永远逐发
@export var bulk_reload_below: int = 0

# 视觉区分
@export var tint_color: Color = Color.WHITE
@export var screen_offset: Vector2 = Vector2.ZERO  # 武器在屏幕上的像素偏移（正 y 向下）
@export var screen_scale: float = 0.0             # 武器视图缩放；0 = 使用 HUD 默认 2.475
@export var sprite_offset: Vector2 = Vector2.ZERO # 贴图内部偏移（纹理像素），用于透明边距很大的图

# ==================== 人机功效 / 改装（参考塔科夫）====================
@export_group("人机功效")
@export_range(0.0, 100.0, 1.0) var ergonomics: float = 50.0  # 越高越稳、后坐回正越快、武器摆动越小

@export_group("改装接口")
@export var modding_enabled: bool = false                    # 整把武器是否开放改装
@export var mod_slots: Array[WeaponModSlotData] = []         # 每个接口单独 enabled

@export_group("标签 / 技能")
@export var tags: Array[String] = []                         # 武器本身的标签（手枪/自动步枪...）
@export_range(0.0, 1.0, 0.05) var mod_tag_exp_multiplier: float = 0.6  # 改装标签的经验收益系数
@export_range(0.0, 1.0, 0.05) var mod_tag_skill_weight: float = 0.5    # 改装标签参与数值修正的权重
@export var skill_exp_per_shot: float = 0.5                  # 每发给标签技能的经验（基础值）

@export_group("右键瞄准")
@export var aim_fov: float = 50.0                # 瞄准时的相机 FOV（越小越近），默认 75 → 50
@export var aim_transition_speed: float = 14.0   # 开镜/收镜过渡速度，越大越快
@export var aim_animation: StringName = &"aim"   # 瞄准时播放的动画名；SpriteFrames 里没有这个动画就只缩放画面
@export_range(0.0, 2.0, 0.05) var aim_spread_multiplier: float = 0.6  # 瞄准时散布倍率（1 = 不变）


# 武器基础标签；改装获得的标签由 AttachmentService 按 WeaponState 计算
func get_base_tags() -> Array[String]:
	return tags


# 手枪槽判定：标签里带 pistol / 手枪
func is_pistol() -> bool:
	return tags.has("pistol") or tags.has("手枪")


# 近战槽判定：标签里带 melee / 近战，或 weapon_class = MELEE
# ==================== 槽位规则（唯一入口） ====================
# 0/1 长枪、2 手枪、3 近战。
# 工具只有 usable_as_weapon=true 且不是套件的才能进近战槽（撬棍、管钳），
# 其余工具/套件永远不能当武器装备。
func is_tool() -> bool:
	return item_type == ItemType.TOOL


func tool_usable_as_weapon() -> bool:
	return bool(get("usable_as_weapon")) and not bool(get("is_kit"))


func is_equippable_weapon() -> bool:
	if is_tool():
		return tool_usable_as_weapon()
	return true


func can_equip_to_slot(index: int) -> bool:
	if index < 0 or index > 3:
		return false
	if is_tool():
		return index == 3 and is_melee() and tool_usable_as_weapon()
	match index:
		0, 1:
			return weapon_class == WeaponClass.LONG
		2:
			return is_pistol()
		3:
			return is_melee()
	return false

func is_melee() -> bool:
	return weapon_class == WeaponClass.MELEE or tags.has("melee") or tags.has("近战")


func get_class_label() -> String:
	if is_melee():
		return "近战"
	if is_pistol():
		return "手枪"
	if weapon_class == WeaponClass.LONG:
		return "长枪"
	return "短枪"


func is_modding_available() -> bool:
	if not modding_enabled:
		return false
	for slot in mod_slots:
		if slot != null and slot.enabled:
			return true
	return false


func get_enabled_mod_slots() -> Array[WeaponModSlotData]:
	var out: Array[WeaponModSlotData] = []
	if not modding_enabled:
		return out
	for slot in mod_slots:
		if slot != null and slot.enabled:
			out.append(slot)
	return out


func has_mod_slot(slot_id: String) -> bool:
	for slot in mod_slots:
		if slot != null and slot.id == slot_id and slot.enabled:
			return true
	return false


func get_mod_slot(slot_id: String) -> WeaponModSlotData:
	for slot in mod_slots:
		if slot != null and slot.id == slot_id and slot.enabled:
			return slot
	return null


func accepts_attachment(attachment: AttachmentData) -> bool:
	if attachment == null:
		return false
	# 配件系列：空 = 通用（旧数据兼容）；非空必须与武器系列一致
	if attachment.series != &"" and attachment.series != series:
		return false
	var slot := get_mod_slot(attachment.slot_id)
	if slot == null:
		return false
	if slot.allowed_tags.is_empty():
		return true
	for tag in attachment.tags:
		if slot.allowed_tags.has(tag):
			return true
	return false


# 耐久影响散布：高于阈值不变；低于阈值线性放大到 max_spread_multiplier
func get_durability_spread_multiplier(current_durability: float) -> float:
	if max_durability <= 0.0:
		return 1.0
	return get_durability_spread_multiplier_ratio(current_durability / max_durability)


# 按耐久比例算枪管散布；部件有自己的上限时用这个
func get_durability_spread_multiplier_ratio(ratio_in: float) -> float:
	var ratio := clampf(ratio_in, 0.0, 1.0)
	if ratio >= durability_accuracy_threshold:
		return 1.0
	var span := maxf(durability_accuracy_threshold, 0.001)
	var t := clampf((durability_accuracy_threshold - ratio) / span, 0.0, 1.0)
	return lerpf(1.0, maxf(durability_max_spread_multiplier, 1.0), t)

# ==================== 枪机 / 枪栓 ====================
# 这类武器没有独立枪机（或枪机不可磨损），故障率天然更低。
func action_durability_enabled() -> bool:
	return has_action and action_max_durability > 0.0 and not is_melee()


# 枪机耐久比例；-1（未初始化）按满耐久算
func get_action_ratio(current_action: float) -> float:
	if not action_durability_enabled():
		return 1.0
	if current_action < 0.0:
		return 1.0
	return clampf(current_action / action_max_durability, 0.0, 1.0)


# 预留的卡壳概率：目前只用于界面/调试展示，不会真的卡壳
func get_jam_chance(current_action: float) -> float:
	if not action_durability_enabled():
		return 0.0
	var ratio := get_action_ratio(current_action)
	var threshold := maxf(jam_threshold, 0.001)
	if ratio >= threshold:
		return 0.0
	return lerpf(0.0, clampf(jam_chance, 0.0, 1.0), (threshold - ratio) / threshold)

# ==================== 后坐力（数据在武器 .tres 里，便于逐把武器调）====================
# 实际应用由 Player/RecoilComponent 完成，这里只描述“这把枪有多跳”
@export_group("后坐力")
@export var recoil_pitch: float = 1.8          # 单发枪口上抬角度（度）
@export var recoil_yaw: float = 0.4            # 单发左右随机偏移（±度）
@export var recoil_max_pitch: float = 10.0     # 连续射击累计上抬的上限（度）
@export var recoil_recovery: float = 9.0       # 回正速度，越大回得越快
@export var recoil_view_kick: float = 6.0      # 2D 武器视觉后坐（像素）
