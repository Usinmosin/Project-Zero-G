class_name ThrownGrenade
extends RigidBody3D

# 被玩家投出的手榴弹：物理飞行 → 引信计时 → 交给 ThrowableService 结算伤害/特效。

var data: ThrowableData = null
var thrower: Node3D = null

var _fuse_left: float = 0.0
var _exploded := false
var _bounce_cooldown := 0.0
var _light: OmniLight3D = null
var _bounce_player: AudioStreamPlayer3D = null

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("thrown_grenade")
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_bounce_player = AudioStreamPlayer3D.new()
	_bounce_player.name = "BounceSound"
	_bounce_player.bus = &"SFX"
	_bounce_player.unit_size = 5.0
	_bounce_player.max_distance = 25.0
	_bounce_player.volume_db = -4.0
	add_child(_bounce_player)


func setup(p_data: ThrowableData, velocity: Vector3, p_thrower: Node3D) -> void:
	data = p_data
	thrower = p_thrower
	_fuse_left = maxf(data.fuse_time, 0.05) if data != null else 3.0
	if physics_material_override != null:
		var phys := physics_material_override.duplicate() as PhysicsMaterial
		phys.bounce = clampf(data.bounce, 0.0, 1.0)
		physics_material_override = phys
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	_build_visual()
	_build_collision()
	_build_light()


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_bounce_cooldown = maxf(_bounce_cooldown - delta, 0.0)
	_fuse_left -= delta
	if _fuse_left <= 0.0:
		_detonate()


func _process(_delta: float) -> void:
	if _light != null and _fuse_left > 0.0:
		var urgency := clampf(1.0 - _fuse_left / maxf(data.fuse_time, 0.1), 0.0, 1.0)
		var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
		_light.light_energy = 0.15 + urgency * 0.8 * blink


func _detonate() -> void:
	if _exploded:
		return
	_exploded = true
	if data != null:
		ThrowableService.detonate(data, global_position, thrower, get_rid())
	queue_free()


func _on_body_entered(_body: Node) -> void:
	if _bounce_cooldown > 0.0 or data == null or data.bounce_sound == null:
		return
	_bounce_cooldown = 0.25
	_bounce_player.stream = data.bounce_sound
	_bounce_player.pitch_scale = randf_range(0.9, 1.1)
	_bounce_player.play()


func _build_collision() -> void:
	var shape: Shape3D
	if data.visual_style == ThrowableData.VisualStyle.STICK:
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.055
		capsule.height = maxf(data.body_height, 0.28)
		shape = capsule
	else:
		var sphere := SphereShape3D.new()
		sphere.radius = maxf(data.body_radius, 0.06)
		shape = sphere
	_collision.shape = shape


func _build_visual() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = data.body_color
	body_mat.roughness = 0.78
	body_mat.metallic = 0.25

	match data.visual_style:
		ThrowableData.VisualStyle.STICK:
			var handle := MeshInstance3D.new()
			var handle_mesh := CylinderMesh.new()
			handle_mesh.top_radius = 0.035
			handle_mesh.bottom_radius = 0.04
			handle_mesh.height = maxf(data.body_height * 0.72, 0.2)
			handle.mesh = handle_mesh
			handle.position.y = -0.06
			var wood := StandardMaterial3D.new()
			wood.albedo_color = Color(0.34, 0.18, 0.08)
			wood.roughness = 0.9
			handle.material_override = wood
			_visual.add_child(handle)

			var head := MeshInstance3D.new()
			var head_mesh := CylinderMesh.new()
			head_mesh.top_radius = 0.07
			head_mesh.bottom_radius = 0.075
			head_mesh.height = 0.13
			head.mesh = head_mesh
			head.position.y = 0.11
			var steel := StandardMaterial3D.new()
			steel.albedo_color = Color(0.26, 0.27, 0.28)
			steel.roughness = 0.55
			steel.metallic = 0.5
			head.material_override = steel
			_visual.add_child(head)
		ThrowableData.VisualStyle.CANISTER:
			var can := MeshInstance3D.new()
			var can_mesh := CylinderMesh.new()
			can_mesh.top_radius = maxf(data.body_radius, 0.06)
			can_mesh.bottom_radius = maxf(data.body_radius, 0.06)
			can_mesh.height = maxf(data.body_height, 0.18)
			can.mesh = can_mesh
			can.material_override = body_mat
			_visual.add_child(can)
			var band := MeshInstance3D.new()
			var band_mesh := CylinderMesh.new()
			band_mesh.top_radius = maxf(data.body_radius, 0.06) * 1.03
			band_mesh.bottom_radius = band_mesh.top_radius
			band_mesh.height = 0.025
			band.mesh = band_mesh
			band.position.y = 0.02
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.1, 0.65, 0.8)
			glow.emission_enabled = true
			glow.emission = Color(0.1, 0.7, 1.0)
			glow.emission_energy_multiplier = 1.5
			band.material_override = glow
			_visual.add_child(band)
		_:
			var sphere := MeshInstance3D.new()
			var sphere_mesh := SphereMesh.new()
			sphere_mesh.radius = maxf(data.body_radius, 0.06)
			sphere_mesh.height = sphere_mesh.radius * 2.0
			sphere.mesh = sphere_mesh
			sphere.material_override = body_mat
			_visual.add_child(sphere)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "FuseGlow"
	_light.light_color = data.explosion_color
	_light.omni_range = 0.9
	_light.light_energy = 0.25
	add_child(_light)
