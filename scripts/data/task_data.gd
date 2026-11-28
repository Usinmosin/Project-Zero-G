extends Resource
class_name TaskData

# 数据驱动任务。放 data/tasks/<id>.tres，TaskService 自动扫描。

@export var id: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var category: String = "主线"
@export var order: int = 0
@export var auto_start: bool = false
@export var prerequisite_task: String = ""
@export var objectives: Array[TaskObjectiveData] = []
@export var reward_currency: int = 0
@export var reward_items: Array[TaskRewardData] = []
@export var reward_affinity_npc: String = ""
@export var reward_affinity: int = 0
