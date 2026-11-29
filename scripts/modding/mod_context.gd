class_name ModContext
extends RefCounted

# 传给 ModScript 的上下文：只暴露注册/查询/日志，不直接给场景树。

var mod_id: String = ""
var root: String = ""
var manifest: Dictionary = {}


func _init(p_mod_id: String = "", p_root: String = "", p_manifest: Dictionary = {}) -> void:
	mod_id = p_mod_id
	root = p_root
	manifest = p_manifest


func register_item(item: ItemData) -> bool:
	if item == null:
		return false
	return ContentRegistry.register_item(item, mod_id)


func get_item(item_id: String) -> ItemData:
	if item_id.contains(":"):
		return ContentRegistry.get_item(item_id)
	return ContentRegistry.get_item(mod_id + ":" + item_id)


func register_content(kind: String, resource: Resource, base_id: String) -> bool:
	return ContentRegistry.register_content(kind, resource, base_id, mod_id)


func icon() -> Texture2D:
	return ModLoader.get_icon(mod_id)


func log(message: String) -> void:
	print("[Mod:%s] %s" % [mod_id, message])
