extends ModScript

# 示例 Mod 脚本：启动时改武器描述、并动态注册一个扩容弹匣。

func on_setup(ctx: ModContext) -> void:
	var pistol := ctx.get_item("wasteland_pistol") as WeaponData
	if pistol != null:
		pistol.description += "（Mod 脚本已加载）"
		pistol.base_value += 50

	var mag := AttachmentData.new()
	mag.id = "wasteland_mag"
	mag.display_name = "废土扩容弹匣"
	mag.description = "脚本动态注册的扩容弹匣：弹容 +8。"
	mag.slot_id = "magazine"
	mag.tags = ["mag_adapter"]
	mag.series = &"wasteland"
	mag.magazine_ammo_bonus = 8
	mag.ergonomics_delta = -2.0
	mag.volume = 0.4
	mag.weight = 0.2
	mag.max_stack = 1
	mag.base_value = 120
	mag.item_type = 6
	mag.icon = ctx.icon()
	ctx.register_item(mag)
	ctx.log("wasteland_pack 脚本完成")