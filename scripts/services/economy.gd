extends Node

# 经济服务（Autoload）：价格与撤离津贴。
# 数据在 data/economy/economy.tres（EconomyConfig），改比例不用改代码。

var config: EconomyConfig


func _ready() -> void:
	config = load("res://data/economy/economy.tres") as EconomyConfig
	if config == null:
		push_warning("Economy: 没有找到 data/economy/economy.tres，使用默认参数")
		config = EconomyConfig.new()


func sell_price(item: ItemData) -> int:
	if item == null:
		return 0
	return maxi(config.min_price, int(floor(item.base_value * config.sell_ratio)))


func buy_price(item: ItemData) -> int:
	if item == null:
		return 0
	return maxi(config.min_price, int(ceil(item.base_value * config.buy_ratio)))


func extraction_bonus(value: int) -> int:
	return maxi(0, config.extraction_base_reward + int(floor(value * config.extraction_bonus_ratio)))
