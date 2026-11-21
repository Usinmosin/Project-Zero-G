extends Resource
class_name AttachmentVisualData

# 单个配件在一把武器上的 2D 美术层。
# 没有 frames / texture 时视为“没有美术”，运行时不会创建任何图层。

@export var weapon_id: String = ""          # 空 = 任意武器；否则只匹配该武器 id
@export var frames: SpriteFrames            # 逐帧配件（推荐，能跟底枪开火/换弹同步）
@export var texture: Texture2D              # 静态配件（可选；不会跟逐帧内部动作）
@export var offset: Vector2 = Vector2.ZERO  # 相对底枪 Sprite 的偏移（像素）
@export var scale: Vector2 = Vector2.ONE
@export var rotation: float = 0.0           # 弧度
@export var z_index: int = 0                # 相对底枪的层级
@export var behind: bool = false            # 画在底枪后面（枪托/背带等）
@export var hide_on_animations: Array[String] = []  # 例如 ["reload"] 时暂时隐藏
@export var aim_animation: StringName = &"aim"      # 瞄准时播放的动画名；该配件的 frames 里没有就跟随底枪（没有贴图则只缩放）


func has_art() -> bool:
	return frames != null or texture != null


func matches_weapon(id: String) -> bool:
	return weapon_id == "" or weapon_id == id
