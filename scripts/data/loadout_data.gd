extends Resource
class_name LoadoutData

# 3 槽位：0/1 长枪，2 短枪。null 表示空槽。
@export var slots: Array[ItemStack] = [null, null, null]
