extends Resource
class_name DialogueChoiceData

# 对话选项。条件/好感度/一次性标记/效果都在数据里，服务负责执行。

@export_multiline var text: String = ""
@export var next_id: String = ""
@export_multiline var hint: String = ""
@export var min_affinity: int = 0
@export var max_affinity: int = 999
@export var affinity_delta: int = 0
@export var once: bool = false
@export var flag: String = ""
@export var effects: Dictionary = {}
