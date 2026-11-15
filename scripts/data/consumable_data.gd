extends ItemData
class_name ConsumableData

# 消耗品静态数据：目前只有医疗回血，后续可加止血/耐力等。
# 数值全部写在 .tres 里，右键“使用”和详情面板都读这里。

@export var heal_amount: float = 20.0
@export var use_time: float = 1.0
@export var use_text: String = ""
@export var restore_blacked_parts: int = 0       # >0：手术，恢复黑肢
@export var surgery_restore_ratio: float = 0.35  # 手术后黑肢恢复到最大生命的比例

@export_group("状态治疗")
@export var cure_bleed: bool = false
@export var cure_burn: bool = false
@export var cure_poison: bool = false
@export var cure_emp: bool = false
