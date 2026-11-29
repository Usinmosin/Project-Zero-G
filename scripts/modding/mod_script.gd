class_name ModScript
extends RefCounted

# Mod 脚本基类。Mod 作者在包里放一个继承本类的脚本，并在 mod.json 里写 "script": "mod.gd"。
# 只提供一个安全钩子：游戏启动、数据扫描完成后调用 on_setup(ctx)。
# 脚本是「受信任」的：没有沙箱，异常会被 ModLoader 记录并跳过后续钩子。

func on_setup(_ctx: ModContext) -> void:
	pass
