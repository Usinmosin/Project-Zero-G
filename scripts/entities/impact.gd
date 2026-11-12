extends Node3D

# 命中特效：粒子播完后自动销毁

@onready var _particles: GPUParticles3D = $Particles


func _ready() -> void:
	# 启动粒子发射
	_particles.emitting = true
	# lifetime + 一点余量后销毁，0.4 + 0.1 = 0.5 秒
	await get_tree().create_timer(_particles.lifetime + 0.1).timeout
	queue_free()
