extends Resource
class_name DialogueNodeData

# 对话节点：一段话 + 选项；没有选项时用 next_id 继续，空 = 结束。

@export var id: String = ""
@export var speaker: String = ""
@export_multiline var text: String = ""
@export var next_id: String = ""
@export var min_affinity: int = 0
@export var max_affinity: int = 999
@export var choices: Array[DialogueChoiceData] = []
