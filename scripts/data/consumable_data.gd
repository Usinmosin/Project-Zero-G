extends ItemData
class_name ConsumableData

# 消耗品静态数据：目前只有医疗回血，后续可加止血/耐力等。
# 数值全部写在 .tres 里，右键“使用”和详情面板都读这里。

@export var heal_amount: float = 20.0
@export var use_time: float = 1.0
@export var use_text: String = ""
