class_name MuzzleFlashLight
extends OmniLight3D

# 开火瞬间的火光：短促点光，瞬间照亮近处墙面/地面，再快速回落到黑暗。
# 环境光是压暗的（data/environment/raid_env.tres），所以这一下会非常明显。
# 用法：flash(能量, 半径, 颜色, 衰减秒数)。能量 <= 0 时完全不发光（近战/消音需求）。

@export var energy_scale: float = 1.0


var _tween: Tween = null


func _ready() -> void:
	shadow_enabled = false            # 出光池靠衰减，不付阴影开销
	light_specular = 0.85
	light_energy = 0.0
	light_color = Color(1.0, 0.72, 0.35)
	omni_range = 6.0
	omni_attenuation = 1.15
	light_indirect_energy = 0.0


func flash(energy: float, radius: float, color: Color, decay: float = 0.1) -> void:
	if energy <= 0.0:
		return
	omni_range = maxf(radius, 0.5)
	light_color = color
	var peak := energy * energy_scale

	# 两段衰减：先掉到 1/3（像火光熄灭），再归零；连发时重置并重新拉起，天然形成闪烁
	light_energy = peak
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "light_energy", peak * 0.33, maxf(decay * 0.3, 0.008))
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "light_energy", 0.0, maxf(decay * 0.7, 0.012))


func is_flashing() -> bool:
	return light_energy > 0.01
