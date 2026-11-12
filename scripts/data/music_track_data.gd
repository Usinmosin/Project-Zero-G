extends Resource
class_name MusicTrackData

# 一首 BGM 的静态数据。放进 data/music/ 后由 MusicManager 自动扫描注册。
# 场景只需要按 id 调用 MusicManager.play("base")。

enum SceneGroup {
	DEFAULT = 0,   # 默认场景：主菜单 / 基地
	LEVEL = 1,     # 关卡场景：Raid
}

@export var id: String = ""
@export var display_name: String = ""
@export var scene_group: SceneGroup = SceneGroup.DEFAULT
@export var priority: int = 0          # 同组多首时，选 priority 最高的
@export var stream: AudioStream
@export var volume_db: float = -8.0
@export var fade_in: float = 2.0
@export var fade_out: float = 1.2
@export var loop: bool = true
@export var bus: StringName = &"Music"

@export_group("战斗音乐")
@export var combat_stream: AudioStream        # 可选：同一首歌的战斗版；为空表示没有战斗音乐
@export var combat_volume_db: float = -9.0
@export var combat_fade_in: float = 1.2
@export var combat_fade_out: float = 1.5


func has_combat_variant() -> bool:
	return combat_stream != null
