class_name CampaignState
extends RefCounted

# 回合制战役状态：和 Profile 分开存，死亡回滚 Profile 时不会把世界倒回去。
# 由 TurnService 持有，SaveSystem 序列化到 user://campaign_<slot>.json。

var turn: int = 1
var areas: Dictionary = {}                 # map_id -> AreaState(dict)
var player_effects: Array[Dictionary] = [] # 回合 buff/debuff
var insurance_claims: Array[Dictionary] = [] # 待理赔
var log: Array[Dictionary] = []            # 最近回合报告
