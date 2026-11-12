extends Node

# SceneManager：场景切换统一入口。P2 先做裸切换，P7 再加淡入淡出。

func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("SceneManager: 场景不存在 " + path)
		return
	get_tree().change_scene_to_file(path)
