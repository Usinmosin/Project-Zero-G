extends Resource
class_name EconomyConfig

# 经济参数：买卖比例、撤离津贴。改这里就能调整整个经济，不用改代码。

@export var sell_ratio: float = 0.7          # 卖给商店：base_value × 0.7
@export var buy_ratio: float = 1.5           # 从商店买：base_value × 1.5
@export var min_price: int = 5               # 最低成交价
@export var extraction_base_reward: int = 50 # 每次成功撤离的保底津贴
@export var extraction_bonus_ratio: float = 0.1 # 额外按带出物估值 × 0.1 发津贴
