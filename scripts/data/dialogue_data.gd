extends Resource
class_name DialogueData

# 一个 NPC 的对话树。数据放 data/dialogues/<npc_id>.tres，新增对话不改代码。

@export var id: String = ""
@export var npc_id: String = ""
@export var start_node_id: String = "greet"
@export var nodes: Array[DialogueNodeData] = []


func node(node_id: String) -> DialogueNodeData:
	for n in nodes:
		if n != null and n.id == node_id:
			return n
	return null
