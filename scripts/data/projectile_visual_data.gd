extends Resource
class_name ProjectileVisualData

# 投射物外观：每把枪可以指定自己的弹丸样式；不指定就用默认样式。
# 只影响视觉，不影响命中/伤害/弹速。

@export var radius: float = 0.02              # 弹芯半径（米）
@export var core_color: Color = Color(1.0, 0.95, 0.72, 1.0)
@export var emission_energy: float = 5.0      # 弹芯自发光强度

@export_group("拖尾")
@export var trail_enabled: bool = true
@export var trail_color: Color = Color(1.0, 0.82, 0.32, 0.75)
@export var trail_length: float = 0.55        # 拖尾长度（米）
@export var trail_width: float = 0.014        # 拖尾横截面

@export_group("光源")
@export var light_enabled: bool = false
@export var light_color: Color = Color(1.0, 0.78, 0.45, 1.0)
@export var light_energy: float = 1.2
@export var light_range: float = 2.5


# 默认样式：暖白色小曳光
static func default_visual() -> ProjectileVisualData:
	return ProjectileVisualData.new()
