extends Resource
class_name TaskObjectiveData

# 单个任务目标。type 由 TaskService 识别，target 为空 = 任意。

@export var type: String = "kill"       # kill / extract / talk / buy / loot_value
@export var target: String = ""         # enemy_id / map_id / npc_id / "npc:item_id"
@export var required: int = 1
@export var description: String = ""
