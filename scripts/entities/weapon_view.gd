extends Control

# WeaponView 控制 2D 武器精灵的动画与外观
# 支持切换武器时更换 SpriteFrames 和颜色
#
# 动画约定（SpriteFrames 推荐包含）：
#   idle / fire / reload
#   reload_empty      空仓换弹（拉枪机/上膛）
#   reload_tactical   战术换弹（未空仓，不拉枪机）
#   reload_stage_1    两段式换弹第一段（退壳/取弹）
#   reload_stage_2    两段式换弹第二段（装填/上膛）
# - fire：每次开火都从第一帧重新播放，即使上一枪的动画还没播完
# - reload_*：播放速度按传入的换弹时长自动缩放
# - 缺少某个 reload_* 时自动回退到 reload；生成变体用 tools/add_reload_variants.gd

@onready var _sprite: AnimatedSprite2D = $WeaponSprite
@onready var _sway: Node = get_node_or_null("WeaponSway")

var _overlay: Sprite2D = null


func _ready() -> void:
	_sprite.animation_finished.connect(_on_animation_finished)


# 配件美术覆盖层：挂在武器精灵下，跟随摆动；texture 为空时隐藏
func set_attachment_overlay(texture: Texture2D) -> void:
	if texture == null:
		if _overlay != null:
			_overlay.visible = false
		return
	if _overlay == null:
		_overlay = Sprite2D.new()
		_overlay.name = "AttachmentOverlay"
		_overlay.centered = true
		_sprite.add_child(_overlay)
	_overlay.texture = texture
	_overlay.visible = true


# 由 WeaponController 在切换武器时调用
# frames 为 null 时默认保留原 SpriteFrames；clear_if_null=true 用于近战空手视图
func set_weapon_frames(frames: SpriteFrames, tint: Color, clear_if_null: bool = false) -> void:
	if frames != null:
		_sprite.sprite_frames = frames
		_sprite.visible = true
	elif clear_if_null:
		_sprite.sprite_frames = null
		_sprite.visible = false
	_sprite.modulate = tint
	play_idle()


func play_idle() -> void:
	if _sprite.sprite_frames == null:
		return
	_sprite.speed_scale = 1.0
	if _sprite.animation != &"idle":
		_sprite.play(&"idle")


# 由 WeaponController 在开火时调用：把后坐力交给 2D 武器手感组件
func kick_recoil(amount: float) -> void:
	if _sway != null and _sway.has_method("add_recoil_kick"):
		_sway.add_recoil_kick(amount)


# 由 WeaponController 在切枪时调用：人机功效影响 2D 武器摆动幅度
func set_handling(ergonomics: float) -> void:
	if _sway != null and _sway.has_method("set_ergonomics"):
		_sway.set_ergonomics(ergonomics)


# 开火动画：不管上一枪播到哪一帧，都从第 0 帧重新播放
func play_fire() -> void:
	if _sprite.sprite_frames == null:
		return
	_sprite.speed_scale = 1.0
	_sprite.stop()
	_sprite.frame = 0
	_sprite.play(&"fire")


# 换弹动画：按时长缩放播放速度，保证动画结束点 = 实际换弹结束点
func play_reload(reload_time: float = -1.0, anim_name: StringName = &"reload") -> void:
	var anim := _resolve_reload_anim(anim_name)
	if _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(anim):
		push_warning("WeaponView: SpriteFrames 缺少换弹动画 %s" % anim)
		return
	_sprite.speed_scale = 1.0
	if reload_time > 0.0:
		var anim_length := _animation_length(anim)
		if anim_length > 0.0:
			# 动画比换弹长 -> 加速；比换弹短 -> 放慢；限制极端值避免看起来像卡住/闪现
			_sprite.speed_scale = clampf(anim_length / reload_time, 0.2, 5.0)
	_sprite.stop()
	_sprite.frame = 0
	_sprite.play(anim)


func _resolve_reload_anim(requested: StringName) -> StringName:
	var frames := _sprite.sprite_frames
	if frames == null:
		return requested
	if frames.has_animation(requested):
		return requested
	# 战术换弹缺失时优先用空仓换弹，再退回通用 reload
	if requested == &"reload_tactical" and frames.has_animation(&"reload_empty"):
		return &"reload_empty"
	if frames.has_animation(&"reload"):
		return &"reload"
	if frames.has_animation(&"reload_empty"):
		return &"reload_empty"
	return requested


func _animation_length(anim: StringName) -> float:
	var frames := _sprite.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return 0.0
	var count := frames.get_frame_count(anim)
	var fps := frames.get_animation_speed(anim)
	if count <= 0 or fps <= 0.0:
		return 0.0
	return float(count) / fps


func _on_animation_finished() -> void:
	var anim := String(_sprite.animation)
	if anim == "fire" or anim.begins_with("reload"):
		play_idle()
