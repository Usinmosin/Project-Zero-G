extends Node3D

# 一次性爆炸表现：火花 + 烟 + 闪光。伤害与音效由 ThrowableService 结算。

@onready var _sparks: GPUParticles3D = $Sparks
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _light: OmniLight3D = $Flash


func setup(color: Color, scale_value: float = 1.0) -> void:
	var s := clampf(scale_value, 0.6, 2.0)
	_sparks.amount = int(round(80.0 * s))
	var spark_mat := _sparks.process_material as ParticleProcessMaterial
	spark_mat.color = color
	spark_mat.scale_min = 0.035 * s
	spark_mat.scale_max = 0.12 * s
	_sparks.restart()
	_sparks.emitting = true

	_smoke.amount = int(round(20.0 * s))
	var smoke_mat := _smoke.process_material as ParticleProcessMaterial
	smoke_mat.scale_min = 0.6 * s
	smoke_mat.scale_max = 1.5 * s
	_smoke.restart()
	_smoke.emitting = true

	_spawn_flash(color, s)
	_light.light_color = color
	_light.omni_range = 7.0 * s
	_light.light_energy = 7.0 * s
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_light, "light_energy", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector3.ONE * s, 0.0)
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(self):
		queue_free()


func _spawn_flash(color: Color, s: float) -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = load("res://textures/fx/spark.png")
	mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flash := MeshInstance3D.new()
	flash.mesh = mesh
	flash.material_override = mat
	flash.position = Vector3(0, 0.4, 0)
	flash.scale = Vector3.ONE * 0.7
	add_child(flash)
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 2.6 * s, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "transparency", 1.0, 0.16)
	tw.chain().tween_callback(flash.queue_free)


func _spawn_shockwave(color: Color, s: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.82
	mesh.outer_radius = 1.0
	mesh.rings = 24
	mesh.ring_segments = 12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.45)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = mat
	ring.rotation_degrees.x = 90
	ring.position = Vector3(0, 0.08, 0)
	ring.scale = Vector3.ONE * 0.2
	add_child(ring)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 3.2 * s, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "transparency", 1.0, 0.4)
	tw.chain().tween_callback(ring.queue_free)
