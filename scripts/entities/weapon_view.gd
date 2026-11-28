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

var _attachment_layers: Array[Dictionary] = []
var _aiming: bool = false
var _aim_anim: StringName = &"aim"

# 没有换弹动画时：把武器贴图整体往下移出屏幕，换弹结束再移回来
var _view_home: Vector2 = Vector2.ZERO
var _view_base: Vector2 = Vector2.ZERO
var _screen_offset: Vector2 = Vector2.ZERO
var _default_sprite_scale: Vector2 = Vector2.ONE
var _reload_hidden: bool = false
var _hide_tween: Tween = null
var _show_tween: Tween = null


func _ready() -> void:
	_view_home = position
	_view_base = _view_home
	_default_sprite_scale = _sprite.scale
	_sprite.animation_finished.connect(_on_animation_finished)
	_sprite.frame_changed.connect(_on_sprite_frame_changed)
	_sprite.animation_changed.connect(_on_sprite_animation_changed)


# 配件美术覆盖层（旧接口，单张静态图，兼容旧资源）
func set_attachment_overlay(texture: Texture2D) -> void:
	if texture == null:
		set_attachment_visuals([])
		return
	var visual := AttachmentVisualData.new()
	visual.texture = texture
	set_attachment_visuals([visual])


# 新接口：每个配件一层；没有 frames/texture 的 visual 直接跳过
func set_attachment_visuals(visuals: Array) -> void:
	_clear_attachment_layers()
	for visual in visuals:
		if visual == null or not (visual is AttachmentVisualData) or not visual.has_art():
			continue
		var layer: Node2D = null
		if visual.frames != null and visual.frames.get_animation_names().size() > 0:
			var animated := AnimatedSprite2D.new()
			animated.sprite_frames = visual.frames
			animated.centered = true
			layer = animated
		elif visual.texture != null:
			var sprite := Sprite2D.new()
			sprite.texture = visual.texture
			sprite.centered = true
			layer = sprite
		if layer == null:
			continue
		layer.name = "AttachmentLayer_%d" % _attachment_layers.size()
		# 配件层和底枪贴图是同一套画布坐标：底枪用 sprite_offset 补偿透明边距时，
		# 配件层也要跟着偏移，否则枪身移动、配件留在原地。
		layer.position = visual.offset + _sprite.offset
		layer.scale = visual.scale
		layer.rotation = visual.rotation
		layer.z_index = visual.z_index
		layer.show_behind_parent = visual.behind
		_sprite.add_child(layer)
		_attachment_layers.append({"node": layer, "visual": visual})
	_sync_attachment_layers()


func _clear_attachment_layers() -> void:
	for entry in _attachment_layers:
		var node := entry.get("node") as Node
		if node != null and is_instance_valid(node):
			node.visible = false
			node.queue_free()
	_attachment_layers.clear()


func _sync_attachment_layers() -> void:
	if _sprite == null:
		return
	var base_anim := String(_sprite.animation)
	var base_frame := _sprite.frame
	for entry in _attachment_layers:
		var layer := entry.get("node") as Node2D
		var visual := entry.get("visual") as AttachmentVisualData
		if layer == null or visual == null or not is_instance_valid(layer):
			continue
		layer.position = visual.offset + _sprite.offset
		layer.visible = not visual.hide_on_animations.has(base_anim)
		if layer is AnimatedSprite2D:
			var animated := layer as AnimatedSprite2D
			var frames := animated.sprite_frames
			if frames == null:
				continue
			# 瞄准时优先用该配件自己 .tres 里配置的瞄准动画；没有就退回底枪当前动画
			var wanted := StringName(base_anim)
			if _aiming and visual.aim_animation != &"":
				wanted = visual.aim_animation
			var anim := wanted
			if not frames.has_animation(anim):
				if frames.has_animation(StringName(base_anim)):
					anim = StringName(base_anim)
				elif frames.has_animation(&"idle"):
					anim = &"idle"
				else:
					var names := frames.get_animation_names()
					if names.size() > 0:
						anim = StringName(names[0])
					else:
						animated.visible = false
						continue
			animated.animation = anim
			var frame_count := frames.get_frame_count(anim)
			animated.frame = clampi(base_frame, 0, maxi(frame_count - 1, 0))
			animated.speed_scale = _sprite.speed_scale


func _on_sprite_frame_changed() -> void:
	_sync_attachment_layers()


func _on_sprite_animation_changed() -> void:
	_sync_attachment_layers()


# 由 WeaponController 在右键瞄准状态变化时调用。
# aim_anim 是这把武器 .tres 里配置的瞄准动画名；SpriteFrames 里没有这个动画就只缩放画面。
func set_aiming(active: bool, aim_anim: StringName = &"aim") -> void:
	var new_anim := aim_anim if aim_anim != &"" else &"aim"
	var same := _aiming == active and _aim_anim == new_anim
	_aiming = active
	_aim_anim = new_anim
	if _sway != null and _sway.has_method("set_aiming"):
		_sway.set_aiming(active)
	if same:
		return
	# 开火/换弹这类一次性动作还在播时，不打断它，只切配件层
	if _is_playing_action():
		_sync_attachment_layers()
	else:
		play_idle()


func is_aiming() -> bool:
	return _aiming


# 当前是否在播 fire / reload* 这类一次性动作
func _is_playing_action() -> bool:
	if _reload_hidden:
		return true
	if _sprite == null:
		return false
	var anim := String(_sprite.animation)
	return anim == "fire" or anim.begins_with("reload")


# 放松状态该播哪个动画：瞄准优先用武器自己的瞄准动画，没有就保持 idle
func _rest_animation() -> StringName:
	var frames := _sprite.sprite_frames
	if frames == null:
		return _sprite.animation
	if _aiming and frames.has_animation(_aim_anim):
		return _aim_anim
	if frames.has_animation(&"idle"):
		return &"idle"
	return _sprite.animation


# 由 WeaponController 在切换武器时调用
# frames 为 null 时默认保留原 SpriteFrames；clear_if_null=true 用于近战空手视图
func set_weapon_frames(frames: SpriteFrames, tint: Color, clear_if_null: bool = false, screen_offset: Vector2 = Vector2.ZERO, screen_scale: float = 0.0, sprite_offset: Vector2 = Vector2.ZERO) -> void:
	_screen_offset = screen_offset
	_sprite.scale = _default_sprite_scale * screen_scale if screen_scale > 0.0 else _default_sprite_scale
	_sprite.offset = sprite_offset
	_view_base = _view_home + _screen_offset
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	_reload_hidden = false
	position = _view_base
	_clear_attachment_layers()
	if frames != null:
		_sprite.sprite_frames = frames
		_sprite.visible = true
	elif clear_if_null:
		_sprite.sprite_frames = null
		_sprite.visible = false
	_sprite.modulate = tint
	play_idle()


func play_idle() -> void:
	show_after_reload()
	if _sprite.sprite_frames == null:
		return
	_sprite.speed_scale = 1.0
	var anim := _rest_animation()
	if _sprite.animation != anim:
		_sprite.play(anim)
	_sync_attachment_layers()


# 由 WeaponController 在开火时调用：把后坐力交给 2D 武器手感组件
func kick_recoil(amount: float) -> void:
	if _sway != null and _sway.has_method("add_recoil_kick"):
		_sway.add_recoil_kick(amount)


# 由 WeaponController 在切枪时调用：人机功效影响 2D 武器摆动幅度
func set_handling(ergonomics: float, skill_sway: float = 1.0) -> void:
	if _sway != null and _sway.has_method("set_ergonomics"):
		_sway.set_ergonomics(ergonomics, skill_sway)


# 开火动画：不管上一枪播到哪一帧，都从第 0 帧重新播放
func play_fire() -> void:
	if _sprite.sprite_frames == null:
		return
	_sprite.speed_scale = 1.0
	_sprite.stop()
	_sprite.frame = 0
	_sprite.play(&"fire")
	_sync_attachment_layers()


# 换弹动画：按时长缩放播放速度，保证动画结束点 = 实际换弹结束点
# 武器 .tres 没指定换弹动画（或 SpriteFrames 里没有）时，改成把贴图移出屏幕
func play_reload(reload_time: float = -1.0, anim_name: StringName = &"reload") -> void:
	if not has_reload_animation(anim_name):
		hide_for_reload()
		return
	show_after_reload()
	var anim := _resolve_reload_anim(anim_name)
	_sprite.speed_scale = 1.0
	if reload_time > 0.0:
		var anim_length := _animation_length(anim)
		if anim_length > 0.0:
			# 动画比换弹长 -> 加速；比换弹短 -> 放慢；限制极端值避免看起来像卡住/闪现
			_sprite.speed_scale = clampf(anim_length / reload_time, 0.2, 5.0)
	_sprite.stop()
	_sprite.frame = 0
	_sprite.play(anim)
	_sync_attachment_layers()


# 这把武器/这个 SpriteFrames 是否有可用的换弹动画
func has_reload_animation(anim_name: StringName) -> bool:
	if _sprite == null or _sprite.sprite_frames == null or anim_name == &"":
		return false
	if _sprite.sprite_frames.has_animation(anim_name):
		return true
	# 只有 reload_* 变体允许回退到通用 reload；其它名字视为没有动画
	if String(anim_name).begins_with("reload"):
		return _sprite.sprite_frames.has_animation(&"reload") \
			or _sprite.sprite_frames.has_animation(&"reload_empty")
	return false


func is_reload_hidden() -> bool:
	return _reload_hidden


# 没有换弹动画：把整把武器（含配件层）往下移出屏幕
func hide_for_reload() -> void:
	if _sprite == null or _reload_hidden:
		return
	_reload_hidden = true
	_sprite.stop()
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()

	var viewport_height := get_viewport_rect().size.y
	var sprite_height := 0.0
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(_sprite.animation):
		var texture := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
		if texture != null:
			sprite_height = float(texture.get_height()) * absf(_sprite.scale.y)
	var target_y := _view_base.y + viewport_height + sprite_height + 200.0
	_hide_tween = create_tween()
	_hide_tween.tween_property(self, "position:y", target_y, 0.18) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


# 换弹结束 / 切枪 / 播放 idle 时把武器移回原位
func show_after_reload() -> void:
	if not _reload_hidden or _sprite == null:
		return
	_reload_hidden = false
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	_show_tween = create_tween()
	_show_tween.tween_property(self, "position:y", _view_home.y, 0.18) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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
